import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bac_pro/core/services/backup/backup_service.dart';
import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/features/curriculum/curriculum_retrieval_service.dart';

const _timestamp = '2026-11-14T12:00:00.000';

Map<String, dynamic> _backup({
  String localPath = '/missing-bac-pro-test/source.pdf',
}) => {
  'format': 'bac_pro_backup_v1',
  'createdAt': _timestamp,
  'subjects': <dynamic>[],
  'lessons': <dynamic>[],
  'tasks': <dynamic>[],
  'flashcards': <dynamic>[],
  'questions': <dynamic>[],
  'mistakes': <dynamic>[],
  'reviews': <dynamic>[],
  'studySessions': <dynamic>[],
  'curriculumDocuments': [
    {
      'id': 1,
      'subjectId': null,
      'lessonId': null,
      'title': 'قوانين الحركة',
      'fileName': 'physics.pdf',
      'localPath': localPath,
      'sourceType': 'curriculum',
      'sha256': List.filled(64, 'a').join(),
      'pageCount': 1,
      'status': 'imported',
      'errorMessage': null,
      'createdAt': _timestamp,
      'updatedAt': _timestamp,
    },
  ],
  'curriculumChunks': [
    {
      'id': 1,
      'documentId': 1,
      'subjectId': null,
      'lessonId': null,
      'pageNumber': 1,
      'chunkIndex': 0,
      'content': 'قانون نيوتن الأول يصف القصور الذاتي.',
      'normalizedText': 'قانون نيوتن الاول يصف القصور الذاتي',
      'tokenEstimate': 7,
      'createdAt': _timestamp,
    },
  ],
  'examPapers': <dynamic>[],
  'examQuestions': <dynamic>[],
};

void main() {
  test(
    'restores indexed curriculum when its original PDF is missing',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await BackupService(db).restorePayloadForTesting(_backup());

      final document = await db.select(db.curriculumDocuments).getSingle();
      expect(document.localPath, isEmpty);
      expect(document.status, 'restored_text_only');
      expect(document.errorMessage, contains('استُعيد النص المفهرس'));

      final chunks = await db.select(db.curriculumChunks).get();
      expect(chunks, hasLength(1));
      expect(chunks.single.content, contains('قانون نيوتن'));

      final hits = await CurriculumRetrievalService(db).search('قانون نيوتن');
      expect(hits, hasLength(1));
      expect(hits.single.pageNumber, 1);
    },
  );

  test(
    'rolls back existing student data when a restore insert fails',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await db.into(db.subjects).insert(
        SubjectsCompanion.insert(name: 'بيانات الطالب الحالية'),
      );
      await db.customStatement('''
        CREATE TRIGGER fail_restore_chunk
        BEFORE INSERT ON curriculum_chunks
        BEGIN
          SELECT RAISE(ABORT, 'forced restore failure');
        END;
      ''');

      await expectLater(
        BackupService(db).restorePayloadForTesting(_backup()),
        throwsA(anything),
      );

      final subjects = await db.select(db.subjects).get();
      expect(subjects, hasLength(1));
      expect(subjects.single.name, 'بيانات الطالب الحالية');
      expect(await db.select(db.curriculumDocuments).get(), isEmpty);
    },
  );

  test(
    'rejects an invalid backup before changing existing student data',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await db.into(db.subjects).insert(
        SubjectsCompanion.insert(name: 'بيانات محفوظة'),
      );
      final invalid = _backup()..remove('lessons');

      await expectLater(
        BackupService(db).restorePayloadForTesting(invalid),
        throwsFormatException,
      );

      final subjects = await db.select(db.subjects).get();
      expect(subjects, hasLength(1));
      expect(subjects.single.name, 'بيانات محفوظة');
    },
  );
}
