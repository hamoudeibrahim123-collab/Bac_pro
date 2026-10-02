import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../database/app_database.dart';
import '../../security/secure_file_guard.dart';

class _BackupSourceFile {
  const _BackupSourceFile({
    required this.sha256,
    required this.fileName,
    required this.path,
    required this.size,
  });

  final String sha256;
  final String fileName;
  final String path;
  final int size;
}

class _RestoreFilePlan {
  const _RestoreFilePlan({
    required this.finalPaths,
    required this.createdFinalPaths,
    required this.stagedPaths,
  });

  final Map<String, String> finalPaths;
  final Set<String> createdFinalPaths;
  final Set<String> stagedPaths;
}

class _PreferenceSnapshot {
  const _PreferenceSnapshot({
    required this.values,
    required this.presentKeys,
    required this.trackedKeys,
  });

  final Map<String, dynamic> values;
  final Set<String> presentKeys;
  final Set<String> trackedKeys;
}

class BackupService {
  final AppDatabase db;

  BackupService(this.db);

  static const int maxBackupArchiveBytes = 512 * 1024 * 1024;
  static const int maxBackupUncompressedBytes = 600 * 1024 * 1024;
  static const int maxBackupEntries = 256;

  Future<void> exportToFile() async {
    final tempRoot = await getTemporaryDirectory();
    final staging = await Directory(
      p.join(
        tempRoot.path,
        'bac_pro_backup_' + DateTime.now().microsecondsSinceEpoch.toString(),
      ),
    ).create(recursive: true);

    try {
      final payload = await _buildPayload(includeCurriculumFiles: false);
      final sourceFiles = await _collectCurriculumSourceFiles();
      if (sourceFiles.length > maxBackupEntries) {
        throw const FormatException(
          'عدد ملفات النسخة الاحتياطية يتجاوز الحد الآمن.',
        );
      }

      final totalBytes = sourceFiles.fold<int>(
        0,
        (total, file) => total + file.size,
      );
      if (totalBytes > maxBackupUncompressedBytes) {
        throw const FormatException(
          'الحجم الإجمالي لملفات النسخة الاحتياطية يتجاوز الحد الآمن.',
        );
      }

      payload['format'] = 'bac_pro_backup_v3';
      payload['curriculumFiles'] = sourceFiles
          .map(
            (file) => {
              'sha256': file.sha256,
              'fileName': file.fileName,
              'size': file.size,
              'entry': 'files/' + file.sha256,
            },
          )
          .toList();

      final manifest = File(p.join(staging.path, 'manifest.json'));
      await manifest.writeAsString(
        const JsonEncoder.withIndent('  ').convert(payload),
        flush: true,
      );

      final archivePath = p.join(staging.path, 'bac_pro_backup.zip');
      final encoder = ZipFileEncoder();
      encoder.create(archivePath);
      await encoder.addFile(manifest, 'manifest.json');
      for (final file in sourceFiles) {
        await encoder.addFile(
          File(file.path),
          'files/' + file.sha256,
        );
      }
      await encoder.close();

      final archiveFile = File(archivePath);
      final archiveSize = await archiveFile.length();
      if (archiveSize > maxBackupArchiveBytes) {
        throw const FormatException(
          'حجم ملف النسخة الاحتياطية المضغوط يتجاوز الحد الآمن.',
        );
      }

      final bytes = await archiveFile.readAsBytes();
      final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final uri = await FilePicker.saveFile(
        dialogTitle: 'حفظ النسخة الاحتياطية',
        fileName: 'bac_pro_backup_' + stamp + '.zip',
        type: FileType.custom,
        allowedExtensions: ['zip'],
        mimeType: 'application/zip',
        bytes: bytes,
      );
      if (uri == null) {
        throw const FileSystemException('تم إلغاء حفظ النسخة الاحتياطية.');
      }
    } finally {
      if (await staging.exists()) {
        await staging.delete(recursive: true);
      }
    }
  }

  Future<bool> importFromPicker() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['zip', 'json'],
    );
    if (picked == null) return false;

    if (p.extension(picked.name).toLowerCase() == '.zip') {
      return _importV3(picked);
    }

    final bytes = await picked.readAsBytes();
    if (bytes.length > SecureFileGuard.maxBackupBytes) {
      throw const FormatException('حجم النسخة الاحتياطية يتجاوز الحد الآمن.');
    }
    final content = utf8.decode(bytes, allowMalformed: false);
    SecureFileGuard.validateBackupText(picked.name, content);
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic> ||
        (decoded['format'] != 'bac_pro_backup_v1' &&
            decoded['format'] != 'bac_pro_backup_v2')) {
      throw const FormatException('ملف النسخة الاحتياطية غير صالح.');
    }

    final restorePayload = Map<String, dynamic>.from(decoded);
    final isV2 = restorePayload['format'] == 'bac_pro_backup_v2';
    _RestoreFilePlan? filePlan;
    _PreferenceSnapshot? preferenceSnapshot;
    var preferencesApplied = false;

    try {
      if (isV2) {
        filePlan = await _prepareRestoreFiles(
          restorePayload['curriculumFiles'],
        );
        restorePayload['curriculumDocuments'] = _rewriteDocumentPaths(
          restorePayload['curriculumDocuments'],
          filePlan.finalPaths,
        );
        preferenceSnapshot = await _snapshotPreferences(
          restorePayload['preferences'],
        );
        preferencesApplied = true;
        await _restorePreferences(restorePayload['preferences']);
      }

      await _restore(restorePayload);
    } catch (error) {
      Object? rollbackError;
      if (preferencesApplied && preferenceSnapshot != null) {
        try {
          await _restorePreferenceSnapshot(preferenceSnapshot);
        } catch (caught) {
          rollbackError = caught;
        }
      }
      if (filePlan != null) {
        await _deleteFiles(filePlan.createdFinalPaths);
        await _deleteFiles(filePlan.stagedPaths);
      }
      if (rollbackError != null) {
        throw StateError(
          'فشل استعادة النسخة الاحتياطية، كما تعذر التراجع عن الإعدادات المحلية: ' +
              rollbackError.toString(),
        );
      }
      throw error;
    }

    if (filePlan != null) {
      await _deleteFiles(filePlan.stagedPaths);
    }
    return true;
  }

  Future<List<_BackupSourceFile>> _collectCurriculumSourceFiles() async {
    final documents = await db.select(db.curriculumDocuments).get();
    final root = p.join(
      (await getApplicationDocumentsDirectory()).path,
      'curriculum',
    );
    final seen = <String>{};
    final files = <_BackupSourceFile>[];

    for (final document in documents) {
      if (!seen.add(document.sha256)) continue;

      final localPath = document.localPath.trim();
      if (localPath.isEmpty ||
          !SecureFileGuard.isInsideDirectory(localPath, root)) {
        throw const FileSystemException(
          'مسار ملف المنهاج غير صالح للنسخ الاحتياطي.',
        );
      }

      final file = File(localPath);
      if (!await file.exists()) {
        throw FileSystemException(
          'ملف المنهاج مفقود ولا يمكن إنشاء نسخة احتياطية مكتملة.',
          localPath,
        );
      }

      final bytes = await file.readAsBytes();
      SecureFileGuard.validatePdf(document.fileName, bytes);
      if (SecureFileGuard.sha256Bytes(bytes) != document.sha256) {
        throw const FormatException('ملف المنهاج تغيّر منذ آخر فهرسة.');
      }

      files.add(
        _BackupSourceFile(
          sha256: document.sha256,
          fileName: SecureFileGuard.safeFileName(document.fileName),
          path: file.path,
          size: bytes.length,
        ),
      );
    }

    return files;
  }

  Future<bool> _importV3(PlatformFile picked) async {
    final pickedLength = picked.lengthSync() ?? await picked.length();
    if (pickedLength == null || pickedLength <= 0) {
      throw const FormatException('ملف النسخة الاحتياطية فارغ أو غير صالح.');
    }
    if (pickedLength > maxBackupArchiveBytes) {
      throw const FormatException(
        'حجم ملف النسخة الاحتياطية يتجاوز الحد الآمن.',
      );
    }

    InputFileStream? input;
    Archive? archive;
    try {
      if (picked.path != null) {
        input = InputFileStream(picked.path!);
        archive = ZipDecoder().decodeStream(input!, verify: true);
      } else {
        final bytes = await picked.readAsBytes();
        if (bytes.length > maxBackupArchiveBytes) {
          throw const FormatException(
            'حجم ملف النسخة الاحتياطية يتجاوز الحد الآمن.',
          );
        }
        archive = ZipDecoder().decodeBytes(bytes, verify: true);
      }

      if (archive!.length == 0 || archive!.length > maxBackupEntries + 1) {
        throw const FormatException(
          'عدد عناصر النسخة الاحتياطية غير صالح.',
        );
      }

      final manifestEntry = archive!.find('manifest.json');
      if (manifestEntry == null ||
          !manifestEntry.isFile ||
          manifestEntry.isSymbolicLink ||
          manifestEntry.size > 10 * 1024 * 1024) {
        throw const FormatException('بيان النسخة الاحتياطية مفقود.');
      }

      final manifestBytes = manifestEntry.readBytes();
      final decoded = jsonDecode(utf8.decode(manifestBytes, allowMalformed: false));
      if (decoded is! Map<String, dynamic> ||
          decoded['format'] != 'bac_pro_backup_v3') {
        throw const FormatException('صيغة النسخة الاحتياطية غير صالحة.');
      }

      final restorePayload = Map<String, dynamic>.from(decoded);
      final filePlan = await _prepareRestoreArchiveFiles(
        archive!,
        restorePayload['curriculumFiles'],
      );
      restorePayload['curriculumDocuments'] = _rewriteDocumentPaths(
        restorePayload['curriculumDocuments'],
        filePlan.finalPaths,
      );

      _PreferenceSnapshot? preferenceSnapshot;
      var preferencesApplied = false;
      try {
        preferenceSnapshot = await _snapshotPreferences(
          restorePayload['preferences'],
        );
        preferencesApplied = true;
        await _restorePreferences(restorePayload['preferences']);
        await _restore(restorePayload);
        return true;
      } catch (error) {
        Object? rollbackError;
        if (preferencesApplied && preferenceSnapshot != null) {
          try {
            await _restorePreferenceSnapshot(preferenceSnapshot);
          } catch (caught) {
            rollbackError = caught;
          }
        }
        await _deleteFiles(filePlan.createdFinalPaths);
        await _deleteFiles(filePlan.stagedPaths);
        if (rollbackError != null) {
          throw StateError(
            'فشل استعادة النسخة الاحتياطية، كما تعذر التراجع عن الإعدادات المحلية: ' +
                rollbackError.toString(),
          );
        }
        rethrow;
      }
    } finally {
      await archive?.clear();
      input?.closeSync();
    }
  }

  /// Validates the v3 archive shape before any entry is decompressed to disk.
  /// Kept public so security tests can exercise the exact production guard.
  static void validateV3ArchiveStructure(
    Archive archive,
    dynamic rawFiles,
  ) {
    if (rawFiles is! List || rawFiles.length > maxBackupEntries) {
      throw const FormatException(
        'ملفات المنهاج في النسخة الاحتياطية غير صالحة.',
      );
    }

    final expected = <String>{'manifest.json'};
    final seenShas = <String>{};
    final seenEntries = <String>{};

    for (final item in rawFiles) {
      if (item is! Map) {
        throw const FormatException('مدخل ملف منهاج غير صالح.');
      }
      final entry = Map<String, dynamic>.from(item);
      final sha = entry['sha256'];
      final entryName = entry['entry'];
      if (sha is! String ||
          !RegExp(r'^[a-fA-F0-9]{64}    Archive archive,
    dynamic raw,
  ) async {
    if (raw == null) {
      return const _RestoreFilePlan(
        finalPaths: <String, String>{},
        createdFinalPaths: <String>{},
        stagedPaths: <String>{},
      );
    }
    validateV3ArchiveStructure(archive, raw);

    validateV3ArchiveStructure(archive, raw);

    if (raw is! List || raw.length > maxBackupEntries) {
      throw const FormatException(
        'ملفات المنهاج في النسخة الاحتياطية غير صالحة.',
      );
    }

    final appDocuments = await getApplicationDocumentsDirectory();
    final root = Directory(p.join(appDocuments.path, 'curriculum'));
    await root.create(recursive: true);
    final stagingRoot = await Directory(
      p.join(
        root.path,
        'restore_staging_' + DateTime.now().microsecondsSinceEpoch.toString(),
      ),
    ).create(recursive: true);

    final finalPaths = <String, String>{};
    final createdFinalPaths = <String>{};
    final stagedPaths = <String>{};
    var totalBytes = 0;

    try {
      for (final item in raw) {
        if (item is! Map) {
          throw const FormatException('مدخل ملف منهاج غير صالح.');
        }

        final entry = Map<String, dynamic>.from(item);
        final sha = entry['sha256'];
        final name = entry['fileName'];
        final size = entry['size'];
        final entryName = entry['entry'];

        if (sha is! String ||
            !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha) ||
            name is! String ||
            size is! int ||
            size < 0 ||
            entryName != 'files/' + sha) {
          throw const FormatException(
            'بيانات ملف المنهاج ناقصة أو غير صالحة.',
          );
        }

        totalBytes += size;
        if (totalBytes > maxBackupUncompressedBytes) {
          throw const FormatException(
            'الحجم غير المضغوط للنسخة الاحتياطية يتجاوز الحد الآمن.',
          );
        }

        final archiveEntry = archive.find(entryName);
        if (archiveEntry == null ||
            !archiveEntry.isFile ||
            archiveEntry.isSymbolicLink ||
            archiveEntry.size != size) {
          throw const FormatException(
            'ملف المنهاج داخل النسخة الاحتياطية غير صالح.',
          );
        }

        final safeName = SecureFileGuard.safeFileName(name);
        final fileName = sha.substring(0, 16) + '_' + safeName;
        final stagedFile = File(p.join(stagingRoot.path, fileName));
        if (!SecureFileGuard.isInsideDirectory(
          stagedFile.path,
          stagingRoot.path,
        )) {
          throw const FileSystemException('مسار استعادة المنهاج غير آمن.');
        }

        final output = OutputFileStream(stagedFile.path);
        try {
          archiveEntry.writeContent(output);
        } finally {
          await output.close();
        }

        await SecureFileGuard.verifyExistingPdf(stagedFile.path, sha);
        stagedPaths.add(stagedFile.path);

        final finalFile = File(p.join(root.path, fileName));
        if (!SecureFileGuard.isInsideDirectory(finalFile.path, root.path)) {
          throw const FileSystemException('مسار ملف الاستعادة غير آمن.');
        }

        if (await finalFile.exists()) {
          await SecureFileGuard.verifyExistingPdf(finalFile.path, sha);
        } else {
          await stagedFile.copy(finalFile.path);
          createdFinalPaths.add(finalFile.path);
        }

        finalPaths[sha] = finalFile.path;
      }

      return _RestoreFilePlan(
        finalPaths: finalPaths,
        createdFinalPaths: createdFinalPaths,
        stagedPaths: stagedPaths,
      );
    } catch (_) {
      await _deleteFiles(createdFinalPaths);
      await _deleteFiles(stagedPaths);
      if (await stagingRoot.exists()) {
        await stagingRoot.delete(recursive: true);
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _buildPayload({
    bool includeCurriculumFiles = true,
  }) async {
    String dt(DateTime? value) => value?.toIso8601String() ?? '';
    final payload = {
      'format': 'bac_pro_backup_v2',
      'createdAt': DateTime.now().toIso8601String(),
      'subjects': (await db.select(db.subjects).get())
          .map(
            (r) => {
              'id': r.id,
              'name': r.name,
              'colorHex': r.colorHex,
              'icon': r.icon,
              'coefficient': r.coefficient,
              'targetMastery': r.targetMastery,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'lessons': (await db.select(db.lessons).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'title': r.title,
              'description': r.description,
              'mastery': r.mastery,
              'estimatedMinutes': r.estimatedMinutes,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'tasks': (await db.select(db.tasks).get())
          .map(
            (r) => {
              'id': r.id,
              'title': r.title,
              'description': r.description,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'dueDate': dt(r.dueDate),
              'priority': r.priority,
              'estimatedMinutes': r.estimatedMinutes,
              'completed': r.completed,
              'completedAt': dt(r.completedAt),
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'notes': (await db.select(db.notes).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'title': r.title,
              'content': r.content,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'formulas': (await db.select(db.formulas).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'name': r.name,
              'expression': r.expression,
              'description': r.description,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'flashcards': (await db.select(db.flashcards).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'front': r.front,
              'back': r.back,
              'tags': r.tags,
              'difficulty': r.difficulty,
              'repetitions': r.repetitions,
              'nextReviewAt': dt(r.nextReviewAt),
              'lastReviewedAt': dt(r.lastReviewedAt),
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'questions': (await db.select(db.questions).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'question': r.question,
              'answer': r.answer,
              'optionsJson': r.optionsJson,
              'explanation': r.explanation,
              'source': r.source,
              'difficulty': r.difficulty,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'mistakes': (await db.select(db.mistakes).get())
          .map(
            (r) => {
              'id': r.id,
              'questionId': r.questionId,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'category': r.category,
              'note': r.note,
              'repetitions': r.repetitions,
              'mastery': r.mastery,
              'nextReviewAt': dt(r.nextReviewAt),
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'reviews': (await db.select(db.reviews).get())
          .map(
            (r) => {
              'id': r.id,
              'flashcardId': r.flashcardId,
              'mistakeId': r.mistakeId,
              'scheduledAt': dt(r.scheduledAt),
              'completedAt': dt(r.completedAt),
              'quality': r.quality,
              'intervalDays': r.intervalDays,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'studySessions': (await db.select(db.studySessions).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'startedAt': dt(r.startedAt),
              'endedAt': dt(r.endedAt),
              'durationMinutes': r.durationMinutes,
              'isFocusSession': r.isFocusSession,
              'sessionType': r.sessionType,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'curriculumDocuments': (await db.select(db.curriculumDocuments).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'title': r.title,
              'fileName': r.fileName,
              'localPath': r.localPath,
              'sourceType': r.sourceType,
              'sha256': r.sha256,
              'pageCount': r.pageCount,
              'status': r.status,
              'errorMessage': r.errorMessage,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'curriculumChunks': (await db.select(db.curriculumChunks).get())
          .map(
            (r) => {
              'id': r.id,
              'documentId': r.documentId,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'pageNumber': r.pageNumber,
              'chunkIndex': r.chunkIndex,
              'content': r.content,
              'normalizedText': r.normalizedText,
              'tokenEstimate': r.tokenEstimate,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'examPapers': (await db.select(db.examPapers).get())
          .map(
            (r) => {
              'id': r.id,
              'year': r.year,
              'branch': r.branch,
              'subjectId': r.subjectId,
              'session': r.session,
              'examType': r.examType,
              'title': r.title,
              'questionDocumentId': r.questionDocumentId,
              'solutionDocumentId': r.solutionDocumentId,
              'markingRubricDocumentId': r.markingRubricDocumentId,
              'sourceUrl': r.sourceUrl,
              'durationMinutes': r.durationMinutes,
              'examDate': dt(r.examDate),
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'examAttempts': (await db.select(db.examAttempts).get())
          .map(
            (r) => {
              'id': r.id,
              'paperId': r.paperId,
              'title': r.title,
              'totalQuestions': r.totalQuestions,
              'answeredQuestions': r.answeredQuestions,
              'correctQuestions': r.correctQuestions,
              'durationSeconds': r.durationSeconds,
              'startedAt': dt(r.startedAt),
              'finishedAt': dt(r.finishedAt),
            },
          )
          .toList(),
      'examAttemptAnswers': (await db.select(db.examAttemptAnswers).get())
          .map(
            (r) => {
              'id': r.id,
              'attemptId': r.attemptId,
              'questionId': r.questionId,
              'correct': r.correct,
              'answeredAt': dt(r.answeredAt),
            },
          )
          .toList(),
      'examQuestions': (await db.select(db.examQuestions).get())
          .map(
            (r) => {
              'id': r.id,
              'paperId': r.paperId,
              'sourceQuestionId': r.sourceQuestionId,
              'questionNumber': r.questionNumber,
              'content': r.content,
              'answer': r.answer,
              'rubric': r.rubric,
              'mark': r.mark,
              'lessonId': r.lessonId,
              'difficulty': r.difficulty,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
    };

    if (includeCurriculumFiles) {
      payload['curriculumFiles'] = await _buildCurriculumFiles();
    }
    payload['preferences'] = await _buildPreferences();
    return payload;
  }

  Future<List<Map<String, dynamic>>> _buildCurriculumFiles() async {
    final documents = await db.select(db.curriculumDocuments).get();
    final root = p.join(
      (await getApplicationDocumentsDirectory()).path,
      'curriculum',
    );
    final seen = <String>{};
    final files = <Map<String, dynamic>>[];
    for (final document in documents) {
      if (!seen.add(document.sha256)) continue;
      final localPath = document.localPath.trim();
      if (localPath.isEmpty ||
          !SecureFileGuard.isInsideDirectory(localPath, root)) {
        throw const FileSystemException(
          'مسار ملف المنهاج غير صالح للنسخ الاحتياطي.',
        );
      }
      final file = File(localPath);
      if (!await file.exists()) {
        throw FileSystemException(
          'ملف المنهاج مفقود ولا يمكن إنشاء نسخة احتياطية مكتملة.',
          localPath,
        );
      }
      final bytes = await file.readAsBytes();
      SecureFileGuard.validatePdf(document.fileName, bytes);
      if (SecureFileGuard.sha256Bytes(bytes) != document.sha256) {
        throw const FormatException('ملف المنهاج تغيّر منذ آخر فهرسة.');
      }
      files.add({
        'sha256': document.sha256,
        'fileName': SecureFileGuard.safeFileName(document.fileName),
        'size': bytes.length,
        'bytesBase64': base64Encode(bytes),
      });
    }
    return files;
  }

  static bool shouldBackupPreferenceKey(String key) {
    const exactKeys = {
      'theme_mode',
      'onboarding_completed',
      'onboarding_branch',
      'daily_study_goal',
      'onboarding_exam_date',
      'onboarding_priority',
      'onboarding_confidence',
      'study_reminders_enabled',
      'learning_memory_state',
      'learning_memory_updated_at',
      'gpa_rows_v1',
      'branch_level_score_branch',
      'bac_pro_api_url',
    };
    return exactKeys.contains(key) ||
        key.startsWith('subject_level_score_') ||
        key.startsWith('branch_level_score_') ||
        key.startsWith('plan_day_') ||
        key.startsWith('plan_completed_items_');
  }

  Future<Map<String, dynamic>> _buildPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final values = <String, dynamic>{};
    for (final key in prefs.getKeys()) {
      if (!shouldBackupPreferenceKey(key)) continue;
      final value = prefs.get(key);
      if (value is String ||
          value is bool ||
          value is int ||
          value is double ||
          value is List<String>) {
        values[key] = value;
      }
    }
    return values;
  }

  Future<_RestoreFilePlan> _prepareRestoreFiles(dynamic raw) async {
    if (raw == null) {
      return const _RestoreFilePlan(
        finalPaths: <String, String>{},
        createdFinalPaths: <String>{},
        stagedPaths: <String>{},
      );
    }
    if (raw is! List) {
      throw const FormatException(
        'ملفات المنهاج في النسخة الاحتياطية غير صالحة.',
      );
    }

    final appDocuments = await getApplicationDocumentsDirectory();
    final root = Directory(p.join(appDocuments.path, 'curriculum'));
    await root.create(recursive: true);

    final stagingRoot = Directory(
      p.join(
        root.path,
        'restore_staging_' + DateTime.now().microsecondsSinceEpoch.toString(),
      ),
    );
    await stagingRoot.create(recursive: true);

    final finalPaths = <String, String>{};
    final createdFinalPaths = <String>{};
    final stagedPaths = <String>{};

    try {
      for (final item in raw) {
        if (item is! Map) {
          throw const FormatException('مدخل ملف منهاج غير صالح.');
        }

        final entry = Map<String, dynamic>.from(item);
        final sha = entry['sha256'];
        final name = entry['fileName'];
        final encoded = entry['bytesBase64'];

        if (sha is! String ||
            !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha) ||
            name is! String ||
            encoded is! String) {
          throw const FormatException('بيانات ملف المنهاج ناقصة أو غير صالحة.');
        }

        final bytes = base64Decode(encoded);
        SecureFileGuard.validatePdf(name, bytes);
        if (SecureFileGuard.sha256Bytes(bytes) != sha) {
          throw const FormatException('فشل التحقق من سلامة ملف المنهاج.');
        }

        final safeName = SecureFileGuard.safeFileName(name);
        final fileName = sha.substring(0, 16) + '_' + safeName;
        final stagedFile = File(p.join(stagingRoot.path, fileName));
        if (!SecureFileGuard.isInsideDirectory(
          stagedFile.path,
          stagingRoot.path,
        )) {
          throw const FileSystemException('مسار استعادة المنهاج غير آمن.');
        }
        await stagedFile.writeAsBytes(bytes, flush: true);
        stagedPaths.add(stagedFile.path);

        final finalFile = File(p.join(root.path, fileName));
        if (!SecureFileGuard.isInsideDirectory(finalFile.path, root.path)) {
          throw const FileSystemException('مسار ملف الاستعادة غير آمن.');
        }

        if (await finalFile.exists()) {
          final existingBytes = await finalFile.readAsBytes();
          SecureFileGuard.validatePdf(finalFile.path, existingBytes);
          if (SecureFileGuard.sha256Bytes(existingBytes) != sha) {
            throw const FormatException(
              'يوجد ملف منهاج محلي مختلف عن الملف الموجود في النسخة الاحتياطية.',
            );
          }
        } else {
          await stagedFile.copy(finalFile.path);
          createdFinalPaths.add(finalFile.path);
        }

        finalPaths[sha] = finalFile.path;
      }

      return _RestoreFilePlan(
        finalPaths: finalPaths,
        createdFinalPaths: createdFinalPaths,
        stagedPaths: stagedPaths,
      );
    } catch (_) {
      await _deleteFiles(createdFinalPaths);
      await _deleteFiles(stagedPaths);
      if (await stagingRoot.exists()) {
        await stagingRoot.delete(recursive: true);
      }
      rethrow;
    }
  }

  List<dynamic> _rewriteDocumentPaths(dynamic raw, Map<String, String> files) {
    if (raw is! List) {
      throw const FormatException('سجلات مستندات المنهاج غير صالحة.');
    }

    return raw.map((item) {
      if (item is! Map) {
        throw const FormatException('سجل مستند منهاج غير صالح.');
      }
      final document = Map<String, dynamic>.from(item);
      final sha = document['sha256'];
      final finalPath = sha is String ? files[sha] : null;
      if (finalPath == null) {
        throw const FormatException(
          'ملف مستند المنهاج مفقود من النسخة الاحتياطية.',
        );
      }
      document['localPath'] = finalPath;
      return document;
    }).toList();
  }

  Future<_PreferenceSnapshot> _snapshotPreferences(dynamic raw) async {
    if (raw == null) {
      return const _PreferenceSnapshot(
        values: <String, dynamic>{},
        presentKeys: <String>{},
        trackedKeys: <String>{},
      );
    }
    if (raw is! Map) {
      throw const FormatException('إعدادات النسخة الاحتياطية غير صالحة.');
    }

    final prefs = await SharedPreferences.getInstance();
    final trackedKeys = raw.keys.whereType<String>().toSet();
    final values = <String, dynamic>{};
    final presentKeys = <String>{};

    for (final key in trackedKeys) {
      if (!prefs.containsKey(key)) continue;
      final value = prefs.get(key);
      if (value is String ||
          value is bool ||
          value is int ||
          value is double ||
          value is List<String>) {
        values[key] = value;
        presentKeys.add(key);
      }
    }

    return _PreferenceSnapshot(
      values: values,
      presentKeys: presentKeys,
      trackedKeys: trackedKeys,
    );
  }

  Future<void> _restorePreferences(dynamic raw) async {
    if (raw == null) return;
    if (raw is! Map) {
      throw const FormatException('إعدادات النسخة الاحتياطية غير صالحة.');
    }

    final prefs = await SharedPreferences.getInstance();
    for (final entry in Map<String, dynamic>.from(raw).entries) {
      final value = entry.value;
      if (value is String) {
        await prefs.setString(entry.key, value);
      } else if (value is bool) {
        await prefs.setBool(entry.key, value);
      } else if (value is int) {
        await prefs.setInt(entry.key, value);
      } else if (value is double) {
        await prefs.setDouble(entry.key, value);
      } else if (value is List && value.every((item) => item is String)) {
        await prefs.setStringList(entry.key, value.cast<String>());
      } else {
        throw FormatException(
          'نوع إعداد غير مدعوم في النسخة الاحتياطية: ' + entry.key,
        );
      }
    }
  }

  Future<void> _restorePreferenceSnapshot(_PreferenceSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in snapshot.trackedKeys) {
      if (snapshot.presentKeys.contains(key)) {
        final value = snapshot.values[key];
        if (value is String) {
          await prefs.setString(key, value);
        } else if (value is bool) {
          await prefs.setBool(key, value);
        } else if (value is int) {
          await prefs.setInt(key, value);
        } else if (value is double) {
          await prefs.setDouble(key, value);
        } else if (value is List<String>) {
          await prefs.setStringList(key, value);
        } else {
          throw StateError('نوع إعداد محلي غير مدعوم أثناء التراجع: ' + key);
        }
      } else {
        await prefs.remove(key);
      }
    }
  }

  Future<void> _deleteFiles(Iterable<String> paths) async {
    for (final path in paths.toSet()) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> _restore(Map<String, dynamic> p) async {
    DateTime? parse(String? value) =>
        value == null || value.isEmpty ? null : DateTime.parse(value);
    DateTime req(String value) => DateTime.parse(value);

    T asMap<T>(dynamic value) => value as T;

    await db.transaction(() async {
      await db.delete(db.examAttemptAnswers).go();
      await db.delete(db.examAttempts).go();
      await db.delete(db.examQuestions).go();
      await db.delete(db.examPapers).go();
      await db.delete(db.curriculumChunks).go();
      await db.delete(db.curriculumDocuments).go();
      await db.delete(db.reviews).go();
      await db.delete(db.mistakes).go();
      await db.delete(db.questions).go();
      await db.delete(db.flashcards).go();
      await db.delete(db.studySessions).go();
      await db.delete(db.formulas).go();
      await db.delete(db.notes).go();
      await db.delete(db.tasks).go();
      await db.delete(db.lessons).go();
      await db.delete(db.subjects).go();

      for (final x in asMap<List<dynamic>>(p['subjects'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.subjects)
            .insert(
              SubjectsCompanion.insert(
                id: Value(r['id'] as int),
                name: r['name'] as String,
                colorHex: Value(r['colorHex'] as String),
                icon: Value(r['icon'] as String?),
                coefficient: Value(r['coefficient'] as int),
                targetMastery: Value(r['targetMastery'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['lessons'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.lessons)
            .insert(
              LessonsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: r['subjectId'] as int,
                title: r['title'] as String,
                description: Value(r['description'] as String?),
                mastery: Value(r['mastery'] as int),
                estimatedMinutes: Value(r['estimatedMinutes'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['tasks'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.tasks)
            .insert(
              TasksCompanion.insert(
                id: Value(r['id'] as int),
                title: r['title'] as String,
                description: Value(r['description'] as String?),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                dueDate: Value(parse(r['dueDate'] as String?)),
                priority: Value(r['priority'] as int),
                estimatedMinutes: Value(r['estimatedMinutes'] as int),
                completed: Value(r['completed'] as bool),
                completedAt: Value(parse(r['completedAt'] as String?)),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['notes'] ?? const <dynamic>[])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.notes)
            .insert(
              NotesCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                title: r['title'] as String,
                content: r['content'] as String,
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(
        p['formulas'] ?? const <dynamic>[],
      )) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.formulas)
            .insert(
              FormulasCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                name: r['name'] as String,
                expression: r['expression'] as String,
                description: Value(r['description'] as String?),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['flashcards'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.flashcards)
            .insert(
              FlashcardsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                front: r['front'] as String,
                back: r['back'] as String,
                tags: Value(r['tags'] as String),
                difficulty: Value(r['difficulty'] as int),
                repetitions: Value(r['repetitions'] as int),
                nextReviewAt: Value(parse(r['nextReviewAt'] as String?)),
                lastReviewedAt: Value(parse(r['lastReviewedAt'] as String?)),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['questions'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.questions)
            .insert(
              QuestionsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                question: r['question'] as String,
                answer: r['answer'] as String,
                optionsJson: Value(r['optionsJson'] as String?),
                explanation: Value(r['explanation'] as String?),
                source: Value(r['source'] as String?),
                difficulty: Value(r['difficulty'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['mistakes'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.mistakes)
            .insert(
              MistakesCompanion.insert(
                id: Value(r['id'] as int),
                questionId: Value(r['questionId'] as int?),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                category: Value(r['category'] as String),
                note: Value(r['note'] as String?),
                repetitions: Value(r['repetitions'] as int),
                mastery: Value(r['mastery'] as int),
                nextReviewAt: Value(parse(r['nextReviewAt'] as String?)),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['reviews'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.reviews)
            .insert(
              ReviewsCompanion.insert(
                id: Value(r['id'] as int),
                flashcardId: Value(r['flashcardId'] as int?),
                mistakeId: Value(r['mistakeId'] as int?),
                scheduledAt: req(r['scheduledAt'] as String),
                completedAt: Value(parse(r['completedAt'] as String?)),
                quality: Value(r['quality'] as int?),
                intervalDays: Value(r['intervalDays'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['studySessions'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.studySessions)
            .insert(
              StudySessionsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                startedAt: req(r['startedAt'] as String),
                endedAt: Value(parse(r['endedAt'] as String?)),
                durationMinutes: r['durationMinutes'] as int,
                isFocusSession: Value(r['isFocusSession'] as bool),
                sessionType: Value(r['sessionType'] as String),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['curriculumDocuments'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.curriculumDocuments)
            .insert(
              CurriculumDocumentsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                title: r['title'] as String,
                fileName: r['fileName'] as String,
                localPath: r['localPath'] as String,
                sourceType: Value(r['sourceType'] as String),
                sha256: r['sha256'] as String,
                pageCount: Value(r['pageCount'] as int),
                status: Value(r['status'] as String),
                errorMessage: Value(r['errorMessage'] as String?),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['curriculumChunks'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.curriculumChunks)
            .insert(
              CurriculumChunksCompanion.insert(
                id: Value(r['id'] as int),
                documentId: r['documentId'] as int,
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                pageNumber: r['pageNumber'] as int,
                chunkIndex: r['chunkIndex'] as int,
                content: r['content'] as String,
                normalizedText: r['normalizedText'] as String,
                tokenEstimate: Value(r['tokenEstimate'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['examPapers'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.examPapers)
            .insert(
              ExamPapersCompanion.insert(
                id: Value(r['id'] as int),
                year: r['year'] as int,
                branch: r['branch'] as String,
                subjectId: Value(r['subjectId'] as int?),
                session: r['session'] as String,
                examType: Value(r['examType'] as String),
                title: r['title'] as String,
                questionDocumentId: Value(r['questionDocumentId'] as int?),
                solutionDocumentId: Value(r['solutionDocumentId'] as int?),
                markingRubricDocumentId: Value(
                  r['markingRubricDocumentId'] as int?,
                ),
                sourceUrl: Value(r['sourceUrl'] as String?),
                durationMinutes: Value(r['durationMinutes'] as int?),
                examDate: Value(parse(r['examDate'] as String?)),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['examQuestions'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.examQuestions)
            .insert(
              ExamQuestionsCompanion.insert(
                id: Value(r['id'] as int),
                paperId: r['paperId'] as int,
                sourceQuestionId: Value(r['sourceQuestionId'] as int?),
                questionNumber: r['questionNumber'] as int,
                content: r['content'] as String,
                answer: Value(r['answer'] as String?),
                rubric: Value(r['rubric'] as String?),
                mark: Value(r['mark'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                difficulty: Value(r['difficulty'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }

      for (final x in asMap<List<dynamic>>(
        p['examAttempts'] ?? const <dynamic>[],
      )) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.examAttempts)
            .insert(
              ExamAttemptsCompanion.insert(
                id: Value(r['id'] as int),
                paperId: Value(r['paperId'] as int?),
                title: r['title'] as String,
                totalQuestions: r['totalQuestions'] as int,
                answeredQuestions: Value(r['answeredQuestions'] as int),
                correctQuestions: Value(r['correctQuestions'] as int),
                durationSeconds: Value(r['durationSeconds'] as int),
                startedAt: req(r['startedAt'] as String),
                finishedAt: Value(parse(r['finishedAt'] as String?)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(
        p['examAttemptAnswers'] ?? const <dynamic>[],
      )) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.examAttemptAnswers)
            .insert(
              ExamAttemptAnswersCompanion.insert(
                id: Value(r['id'] as int),
                attemptId: r['attemptId'] as int,
                questionId: r['questionId'] as int,
                correct: r['correct'] as bool,
                answeredAt: Value(req(r['answeredAt'] as String)),
              ),
            );
      }

      // Restore the derived FTS index from the authoritative curriculum tables.
      await db.customStatement('DELETE FROM curriculum_search');
      await db.customStatement(
        'INSERT INTO curriculum_search (chunk_id, document_id, title, normalized_text) '
        'SELECT c.id, c.document_id, d.title, c.normalized_text '
        'FROM curriculum_chunks c JOIN curriculum_documents d ON d.id = c.document_id',
      );
    });
  }
}
).hasMatch(sha) ||
          entryName != 'files/' + sha ||
          !seenShas.add(sha) ||
          !seenEntries.add(entryName as String)) {
        throw const FormatException(
          'بيانات ملف المنهاج مكررة أو غير صالحة.',
        );
      }
      expected.add(entryName);
    }

    if (archive.length != expected.length) {
      throw const FormatException(
        'النسخة الاحتياطية تحتوي عناصر غير متوقعة.',
      );
    }

    for (final entry in archive) {
      if (entry.isSymbolicLink || !entry.isFile || !expected.contains(entry.name)) {
        throw const FormatException(
          'النسخة الاحتياطية تحتوي عنصرًا غير آمن.',
        );
      }
    }
  }

  /// Validates the v3 archive shape before any entry is decompressed to disk.\n  /// Kept public so security tests can exercise the exact production guard.\n  static void validateV3ArchiveStructure(\n    Archive archive,\n    dynamic rawFiles,\n  ) {\n    if (rawFiles is! List || rawFiles.length > maxBackupEntries) {\n      throw const FormatException(\n        'ملفات المنهاج في النسخة الاحتياطية غير صالحة.',\n      );\n    }\n\n    final expected = <String>{'manifest.json'};\n    final seenShas = <String>{};\n    final seenEntries = <String>{};\n\n    for (final item in rawFiles) {\n      if (item is! Map) {\n        throw const FormatException('مدخل ملف منهاج غير صالح.');\n      }\n      final entry = Map<String, dynamic>.from(item);\n      final sha = entry['sha256'];\n      final entryName = entry['entry'];\n      if (sha is! String ||\n          !RegExp(r'^[a-fA-F0-9]{64}    Archive archive,
    dynamic raw,
  ) async {
    if (raw == null) {
      return const _RestoreFilePlan(
        finalPaths: <String, String>{},
        createdFinalPaths: <String>{},
        stagedPaths: <String>{},
      );
    }
    if (raw is! List || raw.length > maxBackupEntries) {
      throw const FormatException(
        'ملفات المنهاج في النسخة الاحتياطية غير صالحة.',
      );
    }

    final appDocuments = await getApplicationDocumentsDirectory();
    final root = Directory(p.join(appDocuments.path, 'curriculum'));
    await root.create(recursive: true);
    final stagingRoot = await Directory(
      p.join(
        root.path,
        'restore_staging_' + DateTime.now().microsecondsSinceEpoch.toString(),
      ),
    ).create(recursive: true);

    final finalPaths = <String, String>{};
    final createdFinalPaths = <String>{};
    final stagedPaths = <String>{};
    var totalBytes = 0;

    try {
      for (final item in raw) {
        if (item is! Map) {
          throw const FormatException('مدخل ملف منهاج غير صالح.');
        }

        final entry = Map<String, dynamic>.from(item);
        final sha = entry['sha256'];
        final name = entry['fileName'];
        final size = entry['size'];
        final entryName = entry['entry'];

        if (sha is! String ||
            !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha) ||
            name is! String ||
            size is! int ||
            size < 0 ||
            entryName != 'files/' + sha) {
          throw const FormatException(
            'بيانات ملف المنهاج ناقصة أو غير صالحة.',
          );
        }

        totalBytes += size;
        if (totalBytes > maxBackupUncompressedBytes) {
          throw const FormatException(
            'الحجم غير المضغوط للنسخة الاحتياطية يتجاوز الحد الآمن.',
          );
        }

        final archiveEntry = archive.find(entryName);
        if (archiveEntry == null ||
            !archiveEntry.isFile ||
            archiveEntry.isSymbolicLink ||
            archiveEntry.size != size) {
          throw const FormatException(
            'ملف المنهاج داخل النسخة الاحتياطية غير صالح.',
          );
        }

        final safeName = SecureFileGuard.safeFileName(name);
        final fileName = sha.substring(0, 16) + '_' + safeName;
        final stagedFile = File(p.join(stagingRoot.path, fileName));
        if (!SecureFileGuard.isInsideDirectory(
          stagedFile.path,
          stagingRoot.path,
        )) {
          throw const FileSystemException('مسار استعادة المنهاج غير آمن.');
        }

        final output = OutputFileStream(stagedFile.path);
        try {
          archiveEntry.writeContent(output);
        } finally {
          await output.close();
        }

        await SecureFileGuard.verifyExistingPdf(stagedFile.path, sha);
        stagedPaths.add(stagedFile.path);

        final finalFile = File(p.join(root.path, fileName));
        if (!SecureFileGuard.isInsideDirectory(finalFile.path, root.path)) {
          throw const FileSystemException('مسار ملف الاستعادة غير آمن.');
        }

        if (await finalFile.exists()) {
          await SecureFileGuard.verifyExistingPdf(finalFile.path, sha);
        } else {
          await stagedFile.copy(finalFile.path);
          createdFinalPaths.add(finalFile.path);
        }

        finalPaths[sha] = finalFile.path;
      }

      return _RestoreFilePlan(
        finalPaths: finalPaths,
        createdFinalPaths: createdFinalPaths,
        stagedPaths: stagedPaths,
      );
    } catch (_) {
      await _deleteFiles(createdFinalPaths);
      await _deleteFiles(stagedPaths);
      if (await stagingRoot.exists()) {
        await stagingRoot.delete(recursive: true);
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _buildPayload({
    bool includeCurriculumFiles = true,
  }) async {
    String dt(DateTime? value) => value?.toIso8601String() ?? '';
    final payload = {
      'format': 'bac_pro_backup_v2',
      'createdAt': DateTime.now().toIso8601String(),
      'subjects': (await db.select(db.subjects).get())
          .map(
            (r) => {
              'id': r.id,
              'name': r.name,
              'colorHex': r.colorHex,
              'icon': r.icon,
              'coefficient': r.coefficient,
              'targetMastery': r.targetMastery,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'lessons': (await db.select(db.lessons).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'title': r.title,
              'description': r.description,
              'mastery': r.mastery,
              'estimatedMinutes': r.estimatedMinutes,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'tasks': (await db.select(db.tasks).get())
          .map(
            (r) => {
              'id': r.id,
              'title': r.title,
              'description': r.description,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'dueDate': dt(r.dueDate),
              'priority': r.priority,
              'estimatedMinutes': r.estimatedMinutes,
              'completed': r.completed,
              'completedAt': dt(r.completedAt),
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'notes': (await db.select(db.notes).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'title': r.title,
              'content': r.content,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'formulas': (await db.select(db.formulas).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'name': r.name,
              'expression': r.expression,
              'description': r.description,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'flashcards': (await db.select(db.flashcards).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'front': r.front,
              'back': r.back,
              'tags': r.tags,
              'difficulty': r.difficulty,
              'repetitions': r.repetitions,
              'nextReviewAt': dt(r.nextReviewAt),
              'lastReviewedAt': dt(r.lastReviewedAt),
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'questions': (await db.select(db.questions).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'question': r.question,
              'answer': r.answer,
              'optionsJson': r.optionsJson,
              'explanation': r.explanation,
              'source': r.source,
              'difficulty': r.difficulty,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'mistakes': (await db.select(db.mistakes).get())
          .map(
            (r) => {
              'id': r.id,
              'questionId': r.questionId,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'category': r.category,
              'note': r.note,
              'repetitions': r.repetitions,
              'mastery': r.mastery,
              'nextReviewAt': dt(r.nextReviewAt),
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'reviews': (await db.select(db.reviews).get())
          .map(
            (r) => {
              'id': r.id,
              'flashcardId': r.flashcardId,
              'mistakeId': r.mistakeId,
              'scheduledAt': dt(r.scheduledAt),
              'completedAt': dt(r.completedAt),
              'quality': r.quality,
              'intervalDays': r.intervalDays,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'studySessions': (await db.select(db.studySessions).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'startedAt': dt(r.startedAt),
              'endedAt': dt(r.endedAt),
              'durationMinutes': r.durationMinutes,
              'isFocusSession': r.isFocusSession,
              'sessionType': r.sessionType,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'curriculumDocuments': (await db.select(db.curriculumDocuments).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'title': r.title,
              'fileName': r.fileName,
              'localPath': r.localPath,
              'sourceType': r.sourceType,
              'sha256': r.sha256,
              'pageCount': r.pageCount,
              'status': r.status,
              'errorMessage': r.errorMessage,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'curriculumChunks': (await db.select(db.curriculumChunks).get())
          .map(
            (r) => {
              'id': r.id,
              'documentId': r.documentId,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'pageNumber': r.pageNumber,
              'chunkIndex': r.chunkIndex,
              'content': r.content,
              'normalizedText': r.normalizedText,
              'tokenEstimate': r.tokenEstimate,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'examPapers': (await db.select(db.examPapers).get())
          .map(
            (r) => {
              'id': r.id,
              'year': r.year,
              'branch': r.branch,
              'subjectId': r.subjectId,
              'session': r.session,
              'examType': r.examType,
              'title': r.title,
              'questionDocumentId': r.questionDocumentId,
              'solutionDocumentId': r.solutionDocumentId,
              'markingRubricDocumentId': r.markingRubricDocumentId,
              'sourceUrl': r.sourceUrl,
              'durationMinutes': r.durationMinutes,
              'examDate': dt(r.examDate),
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'examAttempts': (await db.select(db.examAttempts).get())
          .map(
            (r) => {
              'id': r.id,
              'paperId': r.paperId,
              'title': r.title,
              'totalQuestions': r.totalQuestions,
              'answeredQuestions': r.answeredQuestions,
              'correctQuestions': r.correctQuestions,
              'durationSeconds': r.durationSeconds,
              'startedAt': dt(r.startedAt),
              'finishedAt': dt(r.finishedAt),
            },
          )
          .toList(),
      'examAttemptAnswers': (await db.select(db.examAttemptAnswers).get())
          .map(
            (r) => {
              'id': r.id,
              'attemptId': r.attemptId,
              'questionId': r.questionId,
              'correct': r.correct,
              'answeredAt': dt(r.answeredAt),
            },
          )
          .toList(),
      'examQuestions': (await db.select(db.examQuestions).get())
          .map(
            (r) => {
              'id': r.id,
              'paperId': r.paperId,
              'sourceQuestionId': r.sourceQuestionId,
              'questionNumber': r.questionNumber,
              'content': r.content,
              'answer': r.answer,
              'rubric': r.rubric,
              'mark': r.mark,
              'lessonId': r.lessonId,
              'difficulty': r.difficulty,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
    };

    if (includeCurriculumFiles) {
      payload['curriculumFiles'] = await _buildCurriculumFiles();
    }
    payload['preferences'] = await _buildPreferences();
    return payload;
  }

  Future<List<Map<String, dynamic>>> _buildCurriculumFiles() async {
    final documents = await db.select(db.curriculumDocuments).get();
    final root = p.join(
      (await getApplicationDocumentsDirectory()).path,
      'curriculum',
    );
    final seen = <String>{};
    final files = <Map<String, dynamic>>[];
    for (final document in documents) {
      if (!seen.add(document.sha256)) continue;
      final localPath = document.localPath.trim();
      if (localPath.isEmpty ||
          !SecureFileGuard.isInsideDirectory(localPath, root)) {
        throw const FileSystemException(
          'مسار ملف المنهاج غير صالح للنسخ الاحتياطي.',
        );
      }
      final file = File(localPath);
      if (!await file.exists()) {
        throw FileSystemException(
          'ملف المنهاج مفقود ولا يمكن إنشاء نسخة احتياطية مكتملة.',
          localPath,
        );
      }
      final bytes = await file.readAsBytes();
      SecureFileGuard.validatePdf(document.fileName, bytes);
      if (SecureFileGuard.sha256Bytes(bytes) != document.sha256) {
        throw const FormatException('ملف المنهاج تغيّر منذ آخر فهرسة.');
      }
      files.add({
        'sha256': document.sha256,
        'fileName': SecureFileGuard.safeFileName(document.fileName),
        'size': bytes.length,
        'bytesBase64': base64Encode(bytes),
      });
    }
    return files;
  }

  static bool shouldBackupPreferenceKey(String key) {
    const exactKeys = {
      'theme_mode',
      'onboarding_completed',
      'onboarding_branch',
      'daily_study_goal',
      'onboarding_exam_date',
      'onboarding_priority',
      'onboarding_confidence',
      'study_reminders_enabled',
      'learning_memory_state',
      'learning_memory_updated_at',
      'gpa_rows_v1',
      'branch_level_score_branch',
      'bac_pro_api_url',
    };
    return exactKeys.contains(key) ||
        key.startsWith('subject_level_score_') ||
        key.startsWith('branch_level_score_') ||
        key.startsWith('plan_day_') ||
        key.startsWith('plan_completed_items_');
  }

  Future<Map<String, dynamic>> _buildPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final values = <String, dynamic>{};
    for (final key in prefs.getKeys()) {
      if (!shouldBackupPreferenceKey(key)) continue;
      final value = prefs.get(key);
      if (value is String ||
          value is bool ||
          value is int ||
          value is double ||
          value is List<String>) {
        values[key] = value;
      }
    }
    return values;
  }

  Future<_RestoreFilePlan> _prepareRestoreFiles(dynamic raw) async {
    if (raw == null) {
      return const _RestoreFilePlan(
        finalPaths: <String, String>{},
        createdFinalPaths: <String>{},
        stagedPaths: <String>{},
      );
    }
    if (raw is! List) {
      throw const FormatException(
        'ملفات المنهاج في النسخة الاحتياطية غير صالحة.',
      );
    }

    final appDocuments = await getApplicationDocumentsDirectory();
    final root = Directory(p.join(appDocuments.path, 'curriculum'));
    await root.create(recursive: true);

    final stagingRoot = Directory(
      p.join(
        root.path,
        'restore_staging_' + DateTime.now().microsecondsSinceEpoch.toString(),
      ),
    );
    await stagingRoot.create(recursive: true);

    final finalPaths = <String, String>{};
    final createdFinalPaths = <String>{};
    final stagedPaths = <String>{};

    try {
      for (final item in raw) {
        if (item is! Map) {
          throw const FormatException('مدخل ملف منهاج غير صالح.');
        }

        final entry = Map<String, dynamic>.from(item);
        final sha = entry['sha256'];
        final name = entry['fileName'];
        final encoded = entry['bytesBase64'];

        if (sha is! String ||
            !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha) ||
            name is! String ||
            encoded is! String) {
          throw const FormatException('بيانات ملف المنهاج ناقصة أو غير صالحة.');
        }

        final bytes = base64Decode(encoded);
        SecureFileGuard.validatePdf(name, bytes);
        if (SecureFileGuard.sha256Bytes(bytes) != sha) {
          throw const FormatException('فشل التحقق من سلامة ملف المنهاج.');
        }

        final safeName = SecureFileGuard.safeFileName(name);
        final fileName = sha.substring(0, 16) + '_' + safeName;
        final stagedFile = File(p.join(stagingRoot.path, fileName));
        if (!SecureFileGuard.isInsideDirectory(
          stagedFile.path,
          stagingRoot.path,
        )) {
          throw const FileSystemException('مسار استعادة المنهاج غير آمن.');
        }
        await stagedFile.writeAsBytes(bytes, flush: true);
        stagedPaths.add(stagedFile.path);

        final finalFile = File(p.join(root.path, fileName));
        if (!SecureFileGuard.isInsideDirectory(finalFile.path, root.path)) {
          throw const FileSystemException('مسار ملف الاستعادة غير آمن.');
        }

        if (await finalFile.exists()) {
          final existingBytes = await finalFile.readAsBytes();
          SecureFileGuard.validatePdf(finalFile.path, existingBytes);
          if (SecureFileGuard.sha256Bytes(existingBytes) != sha) {
            throw const FormatException(
              'يوجد ملف منهاج محلي مختلف عن الملف الموجود في النسخة الاحتياطية.',
            );
          }
        } else {
          await stagedFile.copy(finalFile.path);
          createdFinalPaths.add(finalFile.path);
        }

        finalPaths[sha] = finalFile.path;
      }

      return _RestoreFilePlan(
        finalPaths: finalPaths,
        createdFinalPaths: createdFinalPaths,
        stagedPaths: stagedPaths,
      );
    } catch (_) {
      await _deleteFiles(createdFinalPaths);
      await _deleteFiles(stagedPaths);
      if (await stagingRoot.exists()) {
        await stagingRoot.delete(recursive: true);
      }
      rethrow;
    }
  }

  List<dynamic> _rewriteDocumentPaths(dynamic raw, Map<String, String> files) {
    if (raw is! List) {
      throw const FormatException('سجلات مستندات المنهاج غير صالحة.');
    }

    return raw.map((item) {
      if (item is! Map) {
        throw const FormatException('سجل مستند منهاج غير صالح.');
      }
      final document = Map<String, dynamic>.from(item);
      final sha = document['sha256'];
      final finalPath = sha is String ? files[sha] : null;
      if (finalPath == null) {
        throw const FormatException(
          'ملف مستند المنهاج مفقود من النسخة الاحتياطية.',
        );
      }
      document['localPath'] = finalPath;
      return document;
    }).toList();
  }

  Future<_PreferenceSnapshot> _snapshotPreferences(dynamic raw) async {
    if (raw == null) {
      return const _PreferenceSnapshot(
        values: <String, dynamic>{},
        presentKeys: <String>{},
        trackedKeys: <String>{},
      );
    }
    if (raw is! Map) {
      throw const FormatException('إعدادات النسخة الاحتياطية غير صالحة.');
    }

    final prefs = await SharedPreferences.getInstance();
    final trackedKeys = raw.keys.whereType<String>().toSet();
    final values = <String, dynamic>{};
    final presentKeys = <String>{};

    for (final key in trackedKeys) {
      if (!prefs.containsKey(key)) continue;
      final value = prefs.get(key);
      if (value is String ||
          value is bool ||
          value is int ||
          value is double ||
          value is List<String>) {
        values[key] = value;
        presentKeys.add(key);
      }
    }

    return _PreferenceSnapshot(
      values: values,
      presentKeys: presentKeys,
      trackedKeys: trackedKeys,
    );
  }

  Future<void> _restorePreferences(dynamic raw) async {
    if (raw == null) return;
    if (raw is! Map) {
      throw const FormatException('إعدادات النسخة الاحتياطية غير صالحة.');
    }

    final prefs = await SharedPreferences.getInstance();
    for (final entry in Map<String, dynamic>.from(raw).entries) {
      final value = entry.value;
      if (value is String) {
        await prefs.setString(entry.key, value);
      } else if (value is bool) {
        await prefs.setBool(entry.key, value);
      } else if (value is int) {
        await prefs.setInt(entry.key, value);
      } else if (value is double) {
        await prefs.setDouble(entry.key, value);
      } else if (value is List && value.every((item) => item is String)) {
        await prefs.setStringList(entry.key, value.cast<String>());
      } else {
        throw FormatException(
          'نوع إعداد غير مدعوم في النسخة الاحتياطية: ' + entry.key,
        );
      }
    }
  }

  Future<void> _restorePreferenceSnapshot(_PreferenceSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in snapshot.trackedKeys) {
      if (snapshot.presentKeys.contains(key)) {
        final value = snapshot.values[key];
        if (value is String) {
          await prefs.setString(key, value);
        } else if (value is bool) {
          await prefs.setBool(key, value);
        } else if (value is int) {
          await prefs.setInt(key, value);
        } else if (value is double) {
          await prefs.setDouble(key, value);
        } else if (value is List<String>) {
          await prefs.setStringList(key, value);
        } else {
          throw StateError('نوع إعداد محلي غير مدعوم أثناء التراجع: ' + key);
        }
      } else {
        await prefs.remove(key);
      }
    }
  }

  Future<void> _deleteFiles(Iterable<String> paths) async {
    for (final path in paths.toSet()) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> _restore(Map<String, dynamic> p) async {
    DateTime? parse(String? value) =>
        value == null || value.isEmpty ? null : DateTime.parse(value);
    DateTime req(String value) => DateTime.parse(value);

    T asMap<T>(dynamic value) => value as T;

    await db.transaction(() async {
      await db.delete(db.examAttemptAnswers).go();
      await db.delete(db.examAttempts).go();
      await db.delete(db.examQuestions).go();
      await db.delete(db.examPapers).go();
      await db.delete(db.curriculumChunks).go();
      await db.delete(db.curriculumDocuments).go();
      await db.delete(db.reviews).go();
      await db.delete(db.mistakes).go();
      await db.delete(db.questions).go();
      await db.delete(db.flashcards).go();
      await db.delete(db.studySessions).go();
      await db.delete(db.formulas).go();
      await db.delete(db.notes).go();
      await db.delete(db.tasks).go();
      await db.delete(db.lessons).go();
      await db.delete(db.subjects).go();

      for (final x in asMap<List<dynamic>>(p['subjects'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.subjects)
            .insert(
              SubjectsCompanion.insert(
                id: Value(r['id'] as int),
                name: r['name'] as String,
                colorHex: Value(r['colorHex'] as String),
                icon: Value(r['icon'] as String?),
                coefficient: Value(r['coefficient'] as int),
                targetMastery: Value(r['targetMastery'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['lessons'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.lessons)
            .insert(
              LessonsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: r['subjectId'] as int,
                title: r['title'] as String,
                description: Value(r['description'] as String?),
                mastery: Value(r['mastery'] as int),
                estimatedMinutes: Value(r['estimatedMinutes'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['tasks'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.tasks)
            .insert(
              TasksCompanion.insert(
                id: Value(r['id'] as int),
                title: r['title'] as String,
                description: Value(r['description'] as String?),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                dueDate: Value(parse(r['dueDate'] as String?)),
                priority: Value(r['priority'] as int),
                estimatedMinutes: Value(r['estimatedMinutes'] as int),
                completed: Value(r['completed'] as bool),
                completedAt: Value(parse(r['completedAt'] as String?)),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['notes'] ?? const <dynamic>[])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.notes)
            .insert(
              NotesCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                title: r['title'] as String,
                content: r['content'] as String,
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(
        p['formulas'] ?? const <dynamic>[],
      )) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.formulas)
            .insert(
              FormulasCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                name: r['name'] as String,
                expression: r['expression'] as String,
                description: Value(r['description'] as String?),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['flashcards'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.flashcards)
            .insert(
              FlashcardsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                front: r['front'] as String,
                back: r['back'] as String,
                tags: Value(r['tags'] as String),
                difficulty: Value(r['difficulty'] as int),
                repetitions: Value(r['repetitions'] as int),
                nextReviewAt: Value(parse(r['nextReviewAt'] as String?)),
                lastReviewedAt: Value(parse(r['lastReviewedAt'] as String?)),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['questions'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.questions)
            .insert(
              QuestionsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                question: r['question'] as String,
                answer: r['answer'] as String,
                optionsJson: Value(r['optionsJson'] as String?),
                explanation: Value(r['explanation'] as String?),
                source: Value(r['source'] as String?),
                difficulty: Value(r['difficulty'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['mistakes'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.mistakes)
            .insert(
              MistakesCompanion.insert(
                id: Value(r['id'] as int),
                questionId: Value(r['questionId'] as int?),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                category: Value(r['category'] as String),
                note: Value(r['note'] as String?),
                repetitions: Value(r['repetitions'] as int),
                mastery: Value(r['mastery'] as int),
                nextReviewAt: Value(parse(r['nextReviewAt'] as String?)),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['reviews'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.reviews)
            .insert(
              ReviewsCompanion.insert(
                id: Value(r['id'] as int),
                flashcardId: Value(r['flashcardId'] as int?),
                mistakeId: Value(r['mistakeId'] as int?),
                scheduledAt: req(r['scheduledAt'] as String),
                completedAt: Value(parse(r['completedAt'] as String?)),
                quality: Value(r['quality'] as int?),
                intervalDays: Value(r['intervalDays'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['studySessions'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.studySessions)
            .insert(
              StudySessionsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                startedAt: req(r['startedAt'] as String),
                endedAt: Value(parse(r['endedAt'] as String?)),
                durationMinutes: r['durationMinutes'] as int,
                isFocusSession: Value(r['isFocusSession'] as bool),
                sessionType: Value(r['sessionType'] as String),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['curriculumDocuments'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.curriculumDocuments)
            .insert(
              CurriculumDocumentsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                title: r['title'] as String,
                fileName: r['fileName'] as String,
                localPath: r['localPath'] as String,
                sourceType: Value(r['sourceType'] as String),
                sha256: r['sha256'] as String,
                pageCount: Value(r['pageCount'] as int),
                status: Value(r['status'] as String),
                errorMessage: Value(r['errorMessage'] as String?),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['curriculumChunks'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.curriculumChunks)
            .insert(
              CurriculumChunksCompanion.insert(
                id: Value(r['id'] as int),
                documentId: r['documentId'] as int,
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                pageNumber: r['pageNumber'] as int,
                chunkIndex: r['chunkIndex'] as int,
                content: r['content'] as String,
                normalizedText: r['normalizedText'] as String,
                tokenEstimate: Value(r['tokenEstimate'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['examPapers'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.examPapers)
            .insert(
              ExamPapersCompanion.insert(
                id: Value(r['id'] as int),
                year: r['year'] as int,
                branch: r['branch'] as String,
                subjectId: Value(r['subjectId'] as int?),
                session: r['session'] as String,
                examType: Value(r['examType'] as String),
                title: r['title'] as String,
                questionDocumentId: Value(r['questionDocumentId'] as int?),
                solutionDocumentId: Value(r['solutionDocumentId'] as int?),
                markingRubricDocumentId: Value(
                  r['markingRubricDocumentId'] as int?,
                ),
                sourceUrl: Value(r['sourceUrl'] as String?),
                durationMinutes: Value(r['durationMinutes'] as int?),
                examDate: Value(parse(r['examDate'] as String?)),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['examQuestions'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.examQuestions)
            .insert(
              ExamQuestionsCompanion.insert(
                id: Value(r['id'] as int),
                paperId: r['paperId'] as int,
                sourceQuestionId: Value(r['sourceQuestionId'] as int?),
                questionNumber: r['questionNumber'] as int,
                content: r['content'] as String,
                answer: Value(r['answer'] as String?),
                rubric: Value(r['rubric'] as String?),
                mark: Value(r['mark'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                difficulty: Value(r['difficulty'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }

      for (final x in asMap<List<dynamic>>(
        p['examAttempts'] ?? const <dynamic>[],
      )) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.examAttempts)
            .insert(
              ExamAttemptsCompanion.insert(
                id: Value(r['id'] as int),
                paperId: Value(r['paperId'] as int?),
                title: r['title'] as String,
                totalQuestions: r['totalQuestions'] as int,
                answeredQuestions: Value(r['answeredQuestions'] as int),
                correctQuestions: Value(r['correctQuestions'] as int),
                durationSeconds: Value(r['durationSeconds'] as int),
                startedAt: req(r['startedAt'] as String),
                finishedAt: Value(parse(r['finishedAt'] as String?)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(
        p['examAttemptAnswers'] ?? const <dynamic>[],
      )) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.examAttemptAnswers)
            .insert(
              ExamAttemptAnswersCompanion.insert(
                id: Value(r['id'] as int),
                attemptId: r['attemptId'] as int,
                questionId: r['questionId'] as int,
                correct: r['correct'] as bool,
                answeredAt: Value(req(r['answeredAt'] as String)),
              ),
            );
      }

      // Restore the derived FTS index from the authoritative curriculum tables.
      await db.customStatement('DELETE FROM curriculum_search');
      await db.customStatement(
        'INSERT INTO curriculum_search (chunk_id, document_id, title, normalized_text) '
        'SELECT c.id, c.document_id, d.title, c.normalized_text '
        'FROM curriculum_chunks c JOIN curriculum_documents d ON d.id = c.document_id',
      );
    });
  }
}
).hasMatch(sha) ||\n          entryName is! String ||\n          entryName != 'files/' + sha ||\n          !seenShas.add(sha) ||\n          !seenEntries.add(entryName)) {\n        throw const FormatException(\n          'بيانات ملف المنهاج مكررة أو غير صالحة.',\n        );\n      }\n      expected.add(entryName);\n    }\n\n    if (archive.length != expected.length) {\n      throw const FormatException(\n        'النسخة الاحتياطية تحتوي عناصر غير متوقعة.',\n      );\n    }\n\n    for (final entry in archive) {\n      if (entry.isSymbolicLink ||\n          !entry.isFile ||\n          !expected.contains(entry.name)) {\n        throw const FormatException(\n          'النسخة الاحتياطية تحتوي عنصرًا غير آمن.',\n        );\n      }\n    }\n  }\n\n  Future<_RestoreFilePlan> _prepareRestoreArchiveFiles(
    Archive archive,
    dynamic raw,
  ) async {
    if (raw == null) {
      return const _RestoreFilePlan(
        finalPaths: <String, String>{},
        createdFinalPaths: <String>{},
        stagedPaths: <String>{},
      );
    }
    if (raw is! List || raw.length > maxBackupEntries) {
      throw const FormatException(
        'ملفات المنهاج في النسخة الاحتياطية غير صالحة.',
      );
    }

    final appDocuments = await getApplicationDocumentsDirectory();
    final root = Directory(p.join(appDocuments.path, 'curriculum'));
    await root.create(recursive: true);
    final stagingRoot = await Directory(
      p.join(
        root.path,
        'restore_staging_' + DateTime.now().microsecondsSinceEpoch.toString(),
      ),
    ).create(recursive: true);

    final finalPaths = <String, String>{};
    final createdFinalPaths = <String>{};
    final stagedPaths = <String>{};
    var totalBytes = 0;

    try {
      for (final item in raw) {
        if (item is! Map) {
          throw const FormatException('مدخل ملف منهاج غير صالح.');
        }

        final entry = Map<String, dynamic>.from(item);
        final sha = entry['sha256'];
        final name = entry['fileName'];
        final size = entry['size'];
        final entryName = entry['entry'];

        if (sha is! String ||
            !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha) ||
            name is! String ||
            size is! int ||
            size < 0 ||
            entryName != 'files/' + sha) {
          throw const FormatException(
            'بيانات ملف المنهاج ناقصة أو غير صالحة.',
          );
        }

        totalBytes += size;
        if (totalBytes > maxBackupUncompressedBytes) {
          throw const FormatException(
            'الحجم غير المضغوط للنسخة الاحتياطية يتجاوز الحد الآمن.',
          );
        }

        final archiveEntry = archive.find(entryName);
        if (archiveEntry == null ||
            !archiveEntry.isFile ||
            archiveEntry.isSymbolicLink ||
            archiveEntry.size != size) {
          throw const FormatException(
            'ملف المنهاج داخل النسخة الاحتياطية غير صالح.',
          );
        }

        final safeName = SecureFileGuard.safeFileName(name);
        final fileName = sha.substring(0, 16) + '_' + safeName;
        final stagedFile = File(p.join(stagingRoot.path, fileName));
        if (!SecureFileGuard.isInsideDirectory(
          stagedFile.path,
          stagingRoot.path,
        )) {
          throw const FileSystemException('مسار استعادة المنهاج غير آمن.');
        }

        final output = OutputFileStream(stagedFile.path);
        try {
          archiveEntry.writeContent(output);
        } finally {
          await output.close();
        }

        await SecureFileGuard.verifyExistingPdf(stagedFile.path, sha);
        stagedPaths.add(stagedFile.path);

        final finalFile = File(p.join(root.path, fileName));
        if (!SecureFileGuard.isInsideDirectory(finalFile.path, root.path)) {
          throw const FileSystemException('مسار ملف الاستعادة غير آمن.');
        }

        if (await finalFile.exists()) {
          await SecureFileGuard.verifyExistingPdf(finalFile.path, sha);
        } else {
          await stagedFile.copy(finalFile.path);
          createdFinalPaths.add(finalFile.path);
        }

        finalPaths[sha] = finalFile.path;
      }

      return _RestoreFilePlan(
        finalPaths: finalPaths,
        createdFinalPaths: createdFinalPaths,
        stagedPaths: stagedPaths,
      );
    } catch (_) {
      await _deleteFiles(createdFinalPaths);
      await _deleteFiles(stagedPaths);
      if (await stagingRoot.exists()) {
        await stagingRoot.delete(recursive: true);
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _buildPayload({
    bool includeCurriculumFiles = true,
  }) async {
    String dt(DateTime? value) => value?.toIso8601String() ?? '';
    final payload = {
      'format': 'bac_pro_backup_v2',
      'createdAt': DateTime.now().toIso8601String(),
      'subjects': (await db.select(db.subjects).get())
          .map(
            (r) => {
              'id': r.id,
              'name': r.name,
              'colorHex': r.colorHex,
              'icon': r.icon,
              'coefficient': r.coefficient,
              'targetMastery': r.targetMastery,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'lessons': (await db.select(db.lessons).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'title': r.title,
              'description': r.description,
              'mastery': r.mastery,
              'estimatedMinutes': r.estimatedMinutes,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'tasks': (await db.select(db.tasks).get())
          .map(
            (r) => {
              'id': r.id,
              'title': r.title,
              'description': r.description,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'dueDate': dt(r.dueDate),
              'priority': r.priority,
              'estimatedMinutes': r.estimatedMinutes,
              'completed': r.completed,
              'completedAt': dt(r.completedAt),
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'notes': (await db.select(db.notes).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'title': r.title,
              'content': r.content,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'formulas': (await db.select(db.formulas).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'name': r.name,
              'expression': r.expression,
              'description': r.description,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'flashcards': (await db.select(db.flashcards).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'front': r.front,
              'back': r.back,
              'tags': r.tags,
              'difficulty': r.difficulty,
              'repetitions': r.repetitions,
              'nextReviewAt': dt(r.nextReviewAt),
              'lastReviewedAt': dt(r.lastReviewedAt),
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'questions': (await db.select(db.questions).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'question': r.question,
              'answer': r.answer,
              'optionsJson': r.optionsJson,
              'explanation': r.explanation,
              'source': r.source,
              'difficulty': r.difficulty,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'mistakes': (await db.select(db.mistakes).get())
          .map(
            (r) => {
              'id': r.id,
              'questionId': r.questionId,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'category': r.category,
              'note': r.note,
              'repetitions': r.repetitions,
              'mastery': r.mastery,
              'nextReviewAt': dt(r.nextReviewAt),
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'reviews': (await db.select(db.reviews).get())
          .map(
            (r) => {
              'id': r.id,
              'flashcardId': r.flashcardId,
              'mistakeId': r.mistakeId,
              'scheduledAt': dt(r.scheduledAt),
              'completedAt': dt(r.completedAt),
              'quality': r.quality,
              'intervalDays': r.intervalDays,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'studySessions': (await db.select(db.studySessions).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'startedAt': dt(r.startedAt),
              'endedAt': dt(r.endedAt),
              'durationMinutes': r.durationMinutes,
              'isFocusSession': r.isFocusSession,
              'sessionType': r.sessionType,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'curriculumDocuments': (await db.select(db.curriculumDocuments).get())
          .map(
            (r) => {
              'id': r.id,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'title': r.title,
              'fileName': r.fileName,
              'localPath': r.localPath,
              'sourceType': r.sourceType,
              'sha256': r.sha256,
              'pageCount': r.pageCount,
              'status': r.status,
              'errorMessage': r.errorMessage,
              'createdAt': dt(r.createdAt),
              'updatedAt': dt(r.updatedAt),
            },
          )
          .toList(),
      'curriculumChunks': (await db.select(db.curriculumChunks).get())
          .map(
            (r) => {
              'id': r.id,
              'documentId': r.documentId,
              'subjectId': r.subjectId,
              'lessonId': r.lessonId,
              'pageNumber': r.pageNumber,
              'chunkIndex': r.chunkIndex,
              'content': r.content,
              'normalizedText': r.normalizedText,
              'tokenEstimate': r.tokenEstimate,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'examPapers': (await db.select(db.examPapers).get())
          .map(
            (r) => {
              'id': r.id,
              'year': r.year,
              'branch': r.branch,
              'subjectId': r.subjectId,
              'session': r.session,
              'examType': r.examType,
              'title': r.title,
              'questionDocumentId': r.questionDocumentId,
              'solutionDocumentId': r.solutionDocumentId,
              'markingRubricDocumentId': r.markingRubricDocumentId,
              'sourceUrl': r.sourceUrl,
              'durationMinutes': r.durationMinutes,
              'examDate': dt(r.examDate),
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
      'examAttempts': (await db.select(db.examAttempts).get())
          .map(
            (r) => {
              'id': r.id,
              'paperId': r.paperId,
              'title': r.title,
              'totalQuestions': r.totalQuestions,
              'answeredQuestions': r.answeredQuestions,
              'correctQuestions': r.correctQuestions,
              'durationSeconds': r.durationSeconds,
              'startedAt': dt(r.startedAt),
              'finishedAt': dt(r.finishedAt),
            },
          )
          .toList(),
      'examAttemptAnswers': (await db.select(db.examAttemptAnswers).get())
          .map(
            (r) => {
              'id': r.id,
              'attemptId': r.attemptId,
              'questionId': r.questionId,
              'correct': r.correct,
              'answeredAt': dt(r.answeredAt),
            },
          )
          .toList(),
      'examQuestions': (await db.select(db.examQuestions).get())
          .map(
            (r) => {
              'id': r.id,
              'paperId': r.paperId,
              'sourceQuestionId': r.sourceQuestionId,
              'questionNumber': r.questionNumber,
              'content': r.content,
              'answer': r.answer,
              'rubric': r.rubric,
              'mark': r.mark,
              'lessonId': r.lessonId,
              'difficulty': r.difficulty,
              'createdAt': dt(r.createdAt),
            },
          )
          .toList(),
    };

    if (includeCurriculumFiles) {
      payload['curriculumFiles'] = await _buildCurriculumFiles();
    }
    payload['preferences'] = await _buildPreferences();
    return payload;
  }

  Future<List<Map<String, dynamic>>> _buildCurriculumFiles() async {
    final documents = await db.select(db.curriculumDocuments).get();
    final root = p.join(
      (await getApplicationDocumentsDirectory()).path,
      'curriculum',
    );
    final seen = <String>{};
    final files = <Map<String, dynamic>>[];
    for (final document in documents) {
      if (!seen.add(document.sha256)) continue;
      final localPath = document.localPath.trim();
      if (localPath.isEmpty ||
          !SecureFileGuard.isInsideDirectory(localPath, root)) {
        throw const FileSystemException(
          'مسار ملف المنهاج غير صالح للنسخ الاحتياطي.',
        );
      }
      final file = File(localPath);
      if (!await file.exists()) {
        throw FileSystemException(
          'ملف المنهاج مفقود ولا يمكن إنشاء نسخة احتياطية مكتملة.',
          localPath,
        );
      }
      final bytes = await file.readAsBytes();
      SecureFileGuard.validatePdf(document.fileName, bytes);
      if (SecureFileGuard.sha256Bytes(bytes) != document.sha256) {
        throw const FormatException('ملف المنهاج تغيّر منذ آخر فهرسة.');
      }
      files.add({
        'sha256': document.sha256,
        'fileName': SecureFileGuard.safeFileName(document.fileName),
        'size': bytes.length,
        'bytesBase64': base64Encode(bytes),
      });
    }
    return files;
  }

  static bool shouldBackupPreferenceKey(String key) {
    const exactKeys = {
      'theme_mode',
      'onboarding_completed',
      'onboarding_branch',
      'daily_study_goal',
      'onboarding_exam_date',
      'onboarding_priority',
      'onboarding_confidence',
      'study_reminders_enabled',
      'learning_memory_state',
      'learning_memory_updated_at',
      'gpa_rows_v1',
      'branch_level_score_branch',
      'bac_pro_api_url',
    };
    return exactKeys.contains(key) ||
        key.startsWith('subject_level_score_') ||
        key.startsWith('branch_level_score_') ||
        key.startsWith('plan_day_') ||
        key.startsWith('plan_completed_items_');
  }

  Future<Map<String, dynamic>> _buildPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final values = <String, dynamic>{};
    for (final key in prefs.getKeys()) {
      if (!shouldBackupPreferenceKey(key)) continue;
      final value = prefs.get(key);
      if (value is String ||
          value is bool ||
          value is int ||
          value is double ||
          value is List<String>) {
        values[key] = value;
      }
    }
    return values;
  }

  Future<_RestoreFilePlan> _prepareRestoreFiles(dynamic raw) async {
    if (raw == null) {
      return const _RestoreFilePlan(
        finalPaths: <String, String>{},
        createdFinalPaths: <String>{},
        stagedPaths: <String>{},
      );
    }
    if (raw is! List) {
      throw const FormatException(
        'ملفات المنهاج في النسخة الاحتياطية غير صالحة.',
      );
    }

    final appDocuments = await getApplicationDocumentsDirectory();
    final root = Directory(p.join(appDocuments.path, 'curriculum'));
    await root.create(recursive: true);

    final stagingRoot = Directory(
      p.join(
        root.path,
        'restore_staging_' + DateTime.now().microsecondsSinceEpoch.toString(),
      ),
    );
    await stagingRoot.create(recursive: true);

    final finalPaths = <String, String>{};
    final createdFinalPaths = <String>{};
    final stagedPaths = <String>{};

    try {
      for (final item in raw) {
        if (item is! Map) {
          throw const FormatException('مدخل ملف منهاج غير صالح.');
        }

        final entry = Map<String, dynamic>.from(item);
        final sha = entry['sha256'];
        final name = entry['fileName'];
        final encoded = entry['bytesBase64'];

        if (sha is! String ||
            !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha) ||
            name is! String ||
            encoded is! String) {
          throw const FormatException('بيانات ملف المنهاج ناقصة أو غير صالحة.');
        }

        final bytes = base64Decode(encoded);
        SecureFileGuard.validatePdf(name, bytes);
        if (SecureFileGuard.sha256Bytes(bytes) != sha) {
          throw const FormatException('فشل التحقق من سلامة ملف المنهاج.');
        }

        final safeName = SecureFileGuard.safeFileName(name);
        final fileName = sha.substring(0, 16) + '_' + safeName;
        final stagedFile = File(p.join(stagingRoot.path, fileName));
        if (!SecureFileGuard.isInsideDirectory(
          stagedFile.path,
          stagingRoot.path,
        )) {
          throw const FileSystemException('مسار استعادة المنهاج غير آمن.');
        }
        await stagedFile.writeAsBytes(bytes, flush: true);
        stagedPaths.add(stagedFile.path);

        final finalFile = File(p.join(root.path, fileName));
        if (!SecureFileGuard.isInsideDirectory(finalFile.path, root.path)) {
          throw const FileSystemException('مسار ملف الاستعادة غير آمن.');
        }

        if (await finalFile.exists()) {
          final existingBytes = await finalFile.readAsBytes();
          SecureFileGuard.validatePdf(finalFile.path, existingBytes);
          if (SecureFileGuard.sha256Bytes(existingBytes) != sha) {
            throw const FormatException(
              'يوجد ملف منهاج محلي مختلف عن الملف الموجود في النسخة الاحتياطية.',
            );
          }
        } else {
          await stagedFile.copy(finalFile.path);
          createdFinalPaths.add(finalFile.path);
        }

        finalPaths[sha] = finalFile.path;
      }

      return _RestoreFilePlan(
        finalPaths: finalPaths,
        createdFinalPaths: createdFinalPaths,
        stagedPaths: stagedPaths,
      );
    } catch (_) {
      await _deleteFiles(createdFinalPaths);
      await _deleteFiles(stagedPaths);
      if (await stagingRoot.exists()) {
        await stagingRoot.delete(recursive: true);
      }
      rethrow;
    }
  }

  List<dynamic> _rewriteDocumentPaths(dynamic raw, Map<String, String> files) {
    if (raw is! List) {
      throw const FormatException('سجلات مستندات المنهاج غير صالحة.');
    }

    return raw.map((item) {
      if (item is! Map) {
        throw const FormatException('سجل مستند منهاج غير صالح.');
      }
      final document = Map<String, dynamic>.from(item);
      final sha = document['sha256'];
      final finalPath = sha is String ? files[sha] : null;
      if (finalPath == null) {
        throw const FormatException(
          'ملف مستند المنهاج مفقود من النسخة الاحتياطية.',
        );
      }
      document['localPath'] = finalPath;
      return document;
    }).toList();
  }

  Future<_PreferenceSnapshot> _snapshotPreferences(dynamic raw) async {
    if (raw == null) {
      return const _PreferenceSnapshot(
        values: <String, dynamic>{},
        presentKeys: <String>{},
        trackedKeys: <String>{},
      );
    }
    if (raw is! Map) {
      throw const FormatException('إعدادات النسخة الاحتياطية غير صالحة.');
    }

    final prefs = await SharedPreferences.getInstance();
    final trackedKeys = raw.keys.whereType<String>().toSet();
    final values = <String, dynamic>{};
    final presentKeys = <String>{};

    for (final key in trackedKeys) {
      if (!prefs.containsKey(key)) continue;
      final value = prefs.get(key);
      if (value is String ||
          value is bool ||
          value is int ||
          value is double ||
          value is List<String>) {
        values[key] = value;
        presentKeys.add(key);
      }
    }

    return _PreferenceSnapshot(
      values: values,
      presentKeys: presentKeys,
      trackedKeys: trackedKeys,
    );
  }

  Future<void> _restorePreferences(dynamic raw) async {
    if (raw == null) return;
    if (raw is! Map) {
      throw const FormatException('إعدادات النسخة الاحتياطية غير صالحة.');
    }

    final prefs = await SharedPreferences.getInstance();
    for (final entry in Map<String, dynamic>.from(raw).entries) {
      final value = entry.value;
      if (value is String) {
        await prefs.setString(entry.key, value);
      } else if (value is bool) {
        await prefs.setBool(entry.key, value);
      } else if (value is int) {
        await prefs.setInt(entry.key, value);
      } else if (value is double) {
        await prefs.setDouble(entry.key, value);
      } else if (value is List && value.every((item) => item is String)) {
        await prefs.setStringList(entry.key, value.cast<String>());
      } else {
        throw FormatException(
          'نوع إعداد غير مدعوم في النسخة الاحتياطية: ' + entry.key,
        );
      }
    }
  }

  Future<void> _restorePreferenceSnapshot(_PreferenceSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in snapshot.trackedKeys) {
      if (snapshot.presentKeys.contains(key)) {
        final value = snapshot.values[key];
        if (value is String) {
          await prefs.setString(key, value);
        } else if (value is bool) {
          await prefs.setBool(key, value);
        } else if (value is int) {
          await prefs.setInt(key, value);
        } else if (value is double) {
          await prefs.setDouble(key, value);
        } else if (value is List<String>) {
          await prefs.setStringList(key, value);
        } else {
          throw StateError('نوع إعداد محلي غير مدعوم أثناء التراجع: ' + key);
        }
      } else {
        await prefs.remove(key);
      }
    }
  }

  Future<void> _deleteFiles(Iterable<String> paths) async {
    for (final path in paths.toSet()) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> _restore(Map<String, dynamic> p) async {
    DateTime? parse(String? value) =>
        value == null || value.isEmpty ? null : DateTime.parse(value);
    DateTime req(String value) => DateTime.parse(value);

    T asMap<T>(dynamic value) => value as T;

    await db.transaction(() async {
      await db.delete(db.examAttemptAnswers).go();
      await db.delete(db.examAttempts).go();
      await db.delete(db.examQuestions).go();
      await db.delete(db.examPapers).go();
      await db.delete(db.curriculumChunks).go();
      await db.delete(db.curriculumDocuments).go();
      await db.delete(db.reviews).go();
      await db.delete(db.mistakes).go();
      await db.delete(db.questions).go();
      await db.delete(db.flashcards).go();
      await db.delete(db.studySessions).go();
      await db.delete(db.formulas).go();
      await db.delete(db.notes).go();
      await db.delete(db.tasks).go();
      await db.delete(db.lessons).go();
      await db.delete(db.subjects).go();

      for (final x in asMap<List<dynamic>>(p['subjects'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.subjects)
            .insert(
              SubjectsCompanion.insert(
                id: Value(r['id'] as int),
                name: r['name'] as String,
                colorHex: Value(r['colorHex'] as String),
                icon: Value(r['icon'] as String?),
                coefficient: Value(r['coefficient'] as int),
                targetMastery: Value(r['targetMastery'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['lessons'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.lessons)
            .insert(
              LessonsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: r['subjectId'] as int,
                title: r['title'] as String,
                description: Value(r['description'] as String?),
                mastery: Value(r['mastery'] as int),
                estimatedMinutes: Value(r['estimatedMinutes'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['tasks'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.tasks)
            .insert(
              TasksCompanion.insert(
                id: Value(r['id'] as int),
                title: r['title'] as String,
                description: Value(r['description'] as String?),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                dueDate: Value(parse(r['dueDate'] as String?)),
                priority: Value(r['priority'] as int),
                estimatedMinutes: Value(r['estimatedMinutes'] as int),
                completed: Value(r['completed'] as bool),
                completedAt: Value(parse(r['completedAt'] as String?)),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['notes'] ?? const <dynamic>[])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.notes)
            .insert(
              NotesCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                title: r['title'] as String,
                content: r['content'] as String,
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(
        p['formulas'] ?? const <dynamic>[],
      )) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.formulas)
            .insert(
              FormulasCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                name: r['name'] as String,
                expression: r['expression'] as String,
                description: Value(r['description'] as String?),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['flashcards'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.flashcards)
            .insert(
              FlashcardsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                front: r['front'] as String,
                back: r['back'] as String,
                tags: Value(r['tags'] as String),
                difficulty: Value(r['difficulty'] as int),
                repetitions: Value(r['repetitions'] as int),
                nextReviewAt: Value(parse(r['nextReviewAt'] as String?)),
                lastReviewedAt: Value(parse(r['lastReviewedAt'] as String?)),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['questions'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.questions)
            .insert(
              QuestionsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                question: r['question'] as String,
                answer: r['answer'] as String,
                optionsJson: Value(r['optionsJson'] as String?),
                explanation: Value(r['explanation'] as String?),
                source: Value(r['source'] as String?),
                difficulty: Value(r['difficulty'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['mistakes'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.mistakes)
            .insert(
              MistakesCompanion.insert(
                id: Value(r['id'] as int),
                questionId: Value(r['questionId'] as int?),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                category: Value(r['category'] as String),
                note: Value(r['note'] as String?),
                repetitions: Value(r['repetitions'] as int),
                mastery: Value(r['mastery'] as int),
                nextReviewAt: Value(parse(r['nextReviewAt'] as String?)),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['reviews'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.reviews)
            .insert(
              ReviewsCompanion.insert(
                id: Value(r['id'] as int),
                flashcardId: Value(r['flashcardId'] as int?),
                mistakeId: Value(r['mistakeId'] as int?),
                scheduledAt: req(r['scheduledAt'] as String),
                completedAt: Value(parse(r['completedAt'] as String?)),
                quality: Value(r['quality'] as int?),
                intervalDays: Value(r['intervalDays'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['studySessions'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.studySessions)
            .insert(
              StudySessionsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                startedAt: req(r['startedAt'] as String),
                endedAt: Value(parse(r['endedAt'] as String?)),
                durationMinutes: r['durationMinutes'] as int,
                isFocusSession: Value(r['isFocusSession'] as bool),
                sessionType: Value(r['sessionType'] as String),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['curriculumDocuments'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.curriculumDocuments)
            .insert(
              CurriculumDocumentsCompanion.insert(
                id: Value(r['id'] as int),
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                title: r['title'] as String,
                fileName: r['fileName'] as String,
                localPath: r['localPath'] as String,
                sourceType: Value(r['sourceType'] as String),
                sha256: r['sha256'] as String,
                pageCount: Value(r['pageCount'] as int),
                status: Value(r['status'] as String),
                errorMessage: Value(r['errorMessage'] as String?),
                createdAt: Value(req(r['createdAt'] as String)),
                updatedAt: Value(req(r['updatedAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['curriculumChunks'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.curriculumChunks)
            .insert(
              CurriculumChunksCompanion.insert(
                id: Value(r['id'] as int),
                documentId: r['documentId'] as int,
                subjectId: Value(r['subjectId'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                pageNumber: r['pageNumber'] as int,
                chunkIndex: r['chunkIndex'] as int,
                content: r['content'] as String,
                normalizedText: r['normalizedText'] as String,
                tokenEstimate: Value(r['tokenEstimate'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['examPapers'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.examPapers)
            .insert(
              ExamPapersCompanion.insert(
                id: Value(r['id'] as int),
                year: r['year'] as int,
                branch: r['branch'] as String,
                subjectId: Value(r['subjectId'] as int?),
                session: r['session'] as String,
                examType: Value(r['examType'] as String),
                title: r['title'] as String,
                questionDocumentId: Value(r['questionDocumentId'] as int?),
                solutionDocumentId: Value(r['solutionDocumentId'] as int?),
                markingRubricDocumentId: Value(
                  r['markingRubricDocumentId'] as int?,
                ),
                sourceUrl: Value(r['sourceUrl'] as String?),
                durationMinutes: Value(r['durationMinutes'] as int?),
                examDate: Value(parse(r['examDate'] as String?)),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(p['examQuestions'])) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.examQuestions)
            .insert(
              ExamQuestionsCompanion.insert(
                id: Value(r['id'] as int),
                paperId: r['paperId'] as int,
                sourceQuestionId: Value(r['sourceQuestionId'] as int?),
                questionNumber: r['questionNumber'] as int,
                content: r['content'] as String,
                answer: Value(r['answer'] as String?),
                rubric: Value(r['rubric'] as String?),
                mark: Value(r['mark'] as int?),
                lessonId: Value(r['lessonId'] as int?),
                difficulty: Value(r['difficulty'] as int),
                createdAt: Value(req(r['createdAt'] as String)),
              ),
            );
      }

      for (final x in asMap<List<dynamic>>(
        p['examAttempts'] ?? const <dynamic>[],
      )) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.examAttempts)
            .insert(
              ExamAttemptsCompanion.insert(
                id: Value(r['id'] as int),
                paperId: Value(r['paperId'] as int?),
                title: r['title'] as String,
                totalQuestions: r['totalQuestions'] as int,
                answeredQuestions: Value(r['answeredQuestions'] as int),
                correctQuestions: Value(r['correctQuestions'] as int),
                durationSeconds: Value(r['durationSeconds'] as int),
                startedAt: req(r['startedAt'] as String),
                finishedAt: Value(parse(r['finishedAt'] as String?)),
              ),
            );
      }
      for (final x in asMap<List<dynamic>>(
        p['examAttemptAnswers'] ?? const <dynamic>[],
      )) {
        final r = Map<String, dynamic>.from(x);
        await db
            .into(db.examAttemptAnswers)
            .insert(
              ExamAttemptAnswersCompanion.insert(
                id: Value(r['id'] as int),
                attemptId: r['attemptId'] as int,
                questionId: r['questionId'] as int,
                correct: r['correct'] as bool,
                answeredAt: Value(req(r['answeredAt'] as String)),
              ),
            );
      }

      // Restore the derived FTS index from the authoritative curriculum tables.
      await db.customStatement('DELETE FROM curriculum_search');
      await db.customStatement(
        'INSERT INTO curriculum_search (chunk_id, document_id, title, normalized_text) '
        'SELECT c.id, c.document_id, d.title, c.normalized_text '
        'FROM curriculum_chunks c JOIN curriculum_documents d ON d.id = c.document_id',
      );
    });
  }
}
