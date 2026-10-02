import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/platform/sqlite_exception.dart';
import '../../core/security/secure_file_guard.dart';
import '../../database/app_database.dart';
import 'curriculum_repository.dart';

enum CurriculumSourceType { curriculum, solution, model }

extension CurriculumSourceTypeX on CurriculumSourceType {
  String get value => name;
}

class CurriculumImportResult {
  const CurriculumImportResult({
    required this.documentId,
    required this.pages,
    required this.chunks,
  });

  final int documentId;
  final int pages;
  final int chunks;
}

class CurriculumIngestionService {
  CurriculumIngestionService(this.db);

  final AppDatabase db;

  Future<CurriculumImportResult?> pickAndImport({
    required CurriculumSourceType sourceType,
    int? subjectId,
    int? lessonId,
  }) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (file == null) return null;

    final bytes = await file.readAsBytes();
    final originalName = file.name;
    SecureFileGuard.validatePdf(originalName, bytes);

    final documents = await getApplicationDocumentsDirectory();
    final root = Directory(p.join(documents.path, 'curriculum'));
    await root.create(recursive: true);

    final digest = SecureFileGuard.sha256Bytes(bytes);
    final safeName = SecureFileGuard.safeFileName(originalName);
    final destination = File(
      p.join(root.path, digest.substring(0, 16) + '_' + safeName),
    );

    final repository = CurriculumRepository(db);
    final existing = await repository.findBySha256(digest);
    if (existing != null) {
      return CurriculumImportResult(
        documentId: existing.id,
        pages: existing.pageCount,
        chunks: 0,
      );
    }

    if (!SecureFileGuard.isInsideDirectory(destination.path, root.path)) {
      throw const FileSystemException('مسار الملف غير آمن.');
    }
    if (!await destination.exists()) {
      await destination.writeAsBytes(bytes, flush: true);
    }
    await SecureFileGuard.verifyExistingPdf(destination.path, digest);

    late final int documentId;
    try {
      documentId = await repository.insertDocument(
        CurriculumDocumentsCompanion.insert(
          subjectId: subjectId == null
              ? const Value.absent()
              : Value(subjectId),
          lessonId: lessonId == null ? const Value.absent() : Value(lessonId),
          title: _titleFromName(originalName),
          fileName: originalName,
          localPath: destination.path,
          sourceType: Value(sourceType.value),
          sha256: digest,
          status: const Value('indexing'),
        ),
      );
    } on PlatformSqliteException {
      final concurrent = await repository.findBySha256(digest);
      if (concurrent == null) rethrow;
      return CurriculumImportResult(
        documentId: concurrent.id,
        pages: concurrent.pageCount,
        chunks: 0,
      );
    }

    try {
      await pdfrxFlutterInitialize();
      final pdf = await PdfDocument.openFile(destination.path);
      final pageTexts = <String>[];

      for (final page in pdf.pages) {
        final pageText = await page.loadText();
        pageTexts.add(pageText?.fullText ?? '');
      }
      pdf.dispose();

      final chunks = <CurriculumChunksCompanion>[];
      for (var pageIndex = 0; pageIndex < pageTexts.length; pageIndex++) {
        final pageText = _cleanText(pageTexts[pageIndex]);
        if (pageText.isEmpty) continue;

        final pieces = _chunk(pageText, 1800);
        for (var index = 0; index < pieces.length; index++) {
          final chunkText = pieces[index];
          chunks.add(
            CurriculumChunksCompanion.insert(
              documentId: documentId,
              subjectId: subjectId == null
                  ? const Value.absent()
                  : Value(subjectId),
              lessonId: lessonId == null
                  ? const Value.absent()
                  : Value(lessonId),
              pageNumber: pageIndex + 1,
              chunkIndex: index,
              content: chunkText,
              normalizedText: _normalize(chunkText),
              tokenEstimate: Value(max(1, (chunkText.length / 4).round())),
            ),
          );
        }
      }

      await repository.replaceChunks(documentId, chunks);
      await repository.updateDocument(
        documentId,
        CurriculumDocumentsCompanion(
          pageCount: Value(pageTexts.length),
          status: const Value('ready'),
          errorMessage: const Value.absent(),
          updatedAt: Value(DateTime.now()),
        ),
      );

      return CurriculumImportResult(
        documentId: documentId,
        pages: pageTexts.length,
        chunks: chunks.length,
      );
    } catch (error) {
      await repository.updateDocument(
        documentId,
        CurriculumDocumentsCompanion(
          status: const Value('error'),
          errorMessage: Value(error.toString()),
          updatedAt: Value(DateTime.now()),
        ),
      );
      rethrow;
    }
  }

  String _titleFromName(String name) =>
      p.basenameWithoutExtension(name).replaceAll(RegExp(r'[_-]+'), ' ').trim();

  String _cleanText(String input) => input
      .replaceAll('\u0000', ' ')
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();

  List<String> _chunk(String text, int maxCharacters) {
    if (text.length <= maxCharacters) return [text];

    final result = <String>[];
    var start = 0;
    while (start < text.length) {
      var end = min(start + maxCharacters, text.length);
      if (end < text.length) {
        final boundary = text.lastIndexOf(RegExp(r'[.!؟\n]'), end);
        if (boundary > start + (maxCharacters * 0.55).round()) {
          end = boundary + 1;
        }
      }
      result.add(text.substring(start, end).trim());
      start = end;
    }
    return result.where((item) => item.isNotEmpty).toList();
  }

  String _normalize(String input) => input
      .toLowerCase()
      .replaceAll(RegExp(r'[إأآٱ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'[\u064B-\u065F]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
