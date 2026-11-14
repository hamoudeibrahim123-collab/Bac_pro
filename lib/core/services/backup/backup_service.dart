import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:file_picker/file_picker.dart';

import '../../../database/app_database.dart';
import '../../security/secure_file_guard.dart';
import 'backup_payload_validator.dart';

class BackupService {
  final AppDatabase db;

  BackupService(this.db);

  Future<void> exportToFile() async {
    final payload = await _buildPayload();
    final json = const JsonEncoder.withIndent('  ').convert(payload);
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final uri = await FilePicker.saveFile(
      dialogTitle: 'حفظ النسخة الاحتياطية',
      fileName: 'bac_pro_backup_$stamp.json',
      type: FileType.custom,
      allowedExtensions: ['json'],
      mimeType: 'application/json',
      bytes: Uint8List.fromList(utf8.encode(json)),
    );
    if (uri == null) {
      throw const FileSystemException('تم إلغاء حفظ النسخة الاحتياطية.');
    }
  }

  Future<bool> importFromPicker() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked == null) return false;
    final bytes = await picked.readAsBytes();
    if (bytes.length > SecureFileGuard.maxBackupBytes) {
      throw const FormatException('حجم النسخة الاحتياطية يتجاوز الحد الآمن.');
    }
    final content = utf8.decode(bytes, allowMalformed: false);
    SecureFileGuard.validateBackupText(picked.name, content);
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'bac_pro_backup_v1') {
      throw const FormatException('ملف النسخة الاحتياطية غير صالح.');
    }
    await restorePayloadForTesting(decoded);
    return true;
  }

  /// Validates and restores a decoded backup. Exposed for deterministic
  /// database-level tests; callers importing files must still enforce the
  /// file-size and filename guards before invoking this method.
  @visibleForTesting
  Future<void> restorePayloadForTesting(
    Map<String, dynamic> payload,
  ) async {
    BackupPayloadValidator.validate(payload);
    await _restore(payload);
  }

  @visibleForTesting
  Future<Map<String, dynamic>> buildPayloadForTesting() => _buildPayload();

  Future<Map<String, dynamic>> _buildPayload() async {
    String dt(DateTime? value) => value?.toIso8601String() ?? '';
    return {
      'format': 'bac_pro_backup_v1',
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
          .map((r) => {
                'id': r.id, 'paperId': r.paperId, 'title': r.title,
                'totalQuestions': r.totalQuestions, 'answeredQuestions': r.answeredQuestions,
                'correctQuestions': r.correctQuestions, 'durationSeconds': r.durationSeconds,
                'startedAt': dt(r.startedAt), 'finishedAt': dt(r.finishedAt),
              })
          .toList(),
      'examAttemptAnswers': (await db.select(db.examAttemptAnswers).get())
          .map((r) => {'id': r.id, 'attemptId': r.attemptId, 'questionId': r.questionId, 'correct': r.correct, 'answeredAt': dt(r.answeredAt)})
          .toList(),
      'practiceAttempts': (await db.customSelect(
        'SELECT id, question_id AS questionId, subject_id AS subjectId, '
        'lesson_id AS lessonId, concept_tag AS conceptTag, source, '
        'response_text AS responseText, is_correct AS isCorrect, '
        'response_time_seconds AS responseTimeSeconds, difficulty, '
        'hints_used AS hintsUsed, confidence, error_category AS errorCategory, '
        'occurred_at AS occurredAt FROM practice_attempts ORDER BY id',
      ).get()).map((row) {
        final data = Map<String, dynamic>.from(row.data);
        data['isCorrect'] = data['isCorrect'] == 1;
        return data;
      }).toList(),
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
  }

  Future<void> _restore(Map<String, dynamic> p) async {
    DateTime? parse(String? value) =>
        value == null || value.isEmpty ? null : DateTime.parse(value);
    DateTime req(String value) => DateTime.parse(value);

    T asMap<T>(dynamic value) => value as T;

    await db.transaction(() async {
      await db.delete(db.examAttemptAnswers).go();
      await db.customStatement('DELETE FROM practice_attempts');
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
        await db.into(db.notes).insert(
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
      for (final x in asMap<List<dynamic>>(p['formulas'] ?? const <dynamic>[])) {
        final r = Map<String, dynamic>.from(x);
        await db.into(db.formulas).insert(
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
      for (final x in asMap<List<dynamic>>(
        p['practiceAttempts'] ?? const <dynamic>[],
      )) {
        final r = Map<String, dynamic>.from(x);
        await db.customStatement(
          'INSERT INTO practice_attempts '
          '(id, question_id, subject_id, lesson_id, concept_tag, source, '
          'response_text, is_correct, response_time_seconds, difficulty, '
          'hints_used, confidence, error_category, occurred_at) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            Variable.withInt(r['id'] as int),
            Variable.withInt(r['questionId'] as int),
            Variable<int>(r['subjectId'] as int?, DriftSqlType.int),
            Variable<int>(r['lessonId'] as int?, DriftSqlType.int),
            Variable<String>(r['conceptTag'] as String?, DriftSqlType.string),
            Variable.withString(r['source'] as String),
            Variable<String>(r['responseText'] as String?, DriftSqlType.string),
            Variable.withInt((r['isCorrect'] as bool) ? 1 : 0),
            Variable.withInt(r['responseTimeSeconds'] as int),
            Variable.withInt(r['difficulty'] as int),
            Variable.withInt(r['hintsUsed'] as int),
            Variable<int>(r['confidence'] as int?, DriftSqlType.int),
            Variable<String>(r['errorCategory'] as String?, DriftSqlType.string),
            Variable.withString(req(r['occurredAt'] as String).toIso8601String()),
          ],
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
        // A backup can be restored on another device where the original
        // absolute file path does not exist. Keep the indexed text/chunks
        // usable, but never advertise a broken PDF path as a ready document.
        final originalPath = r['localPath'] as String;
        final sourceFileExists =
            originalPath.isNotEmpty && await File(originalPath).exists();
        await db.into(db.curriculumDocuments).insert(
          CurriculumDocumentsCompanion.insert(
            id: Value(r['id'] as int),
            subjectId: Value(r['subjectId'] as int?),
            lessonId: Value(r['lessonId'] as int?),
            title: r['title'] as String,
            fileName: r['fileName'] as String,
            localPath: sourceFileExists ? originalPath : '',
            sourceType: Value(r['sourceType'] as String),
            sha256: r['sha256'] as String,
            pageCount: Value(r['pageCount'] as int),
            status: Value(
              sourceFileExists ? r['status'] as String : 'restored_text_only',
            ),
            errorMessage: Value(
              sourceFileExists
                  ? r['errorMessage'] as String?
                  : 'استُعيد النص المفهرس، لكن ملف PDF الأصلي غير موجود على هذا الجهاز.',
            ),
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

      for (final x in asMap<List<dynamic>>(p['examAttempts'] ?? const <dynamic>[])) {
        final r = Map<String, dynamic>.from(x);
        await db.into(db.examAttempts).insert(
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
      for (final x in asMap<List<dynamic>>(p['examAttemptAnswers'] ?? const <dynamic>[])) {
        final r = Map<String, dynamic>.from(x);
        await db.into(db.examAttemptAnswers).insert(
          ExamAttemptAnswersCompanion.insert(
            id: Value(r['id'] as int),
            attemptId: r['attemptId'] as int,
            questionId: r['questionId'] as int,
            correct: r['correct'] as bool,
            answeredAt: Value(req(r['answeredAt'] as String)),
          ),
        );
      }    });
  }
}
