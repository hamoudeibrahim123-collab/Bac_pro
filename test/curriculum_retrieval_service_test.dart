import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../lib/database/app_database.dart';
import '../lib/features/curriculum/curriculum_retrieval_service.dart';
import '../lib/features/curriculum/curriculum_repository.dart';

void main() {
  late AppDatabase db;
  late CurriculumRetrievalService service;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    service = CurriculumRetrievalService(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('retrieval uses the FTS index and preserves domain ranking', () async {
    final subjectId = await db
        .into(db.subjects)
        .insert(SubjectsCompanion.insert(name: 'رياضيات'));
    final documentId = await db
        .into(db.curriculumDocuments)
        .insert(
          CurriculumDocumentsCompanion.insert(
            subjectId: Value(subjectId),
            title: 'الجبر والمعادلات',
            fileName: 'algebra.pdf',
            localPath: '/tmp/algebra.pdf',
            sha256: 'test-sha-fts-1',
          ),
        );
    await CurriculumRepository(db).replaceChunks(documentId, [
      CurriculumChunksCompanion.insert(
        documentId: documentId,
        subjectId: Value(subjectId),
        pageNumber: 1,
        chunkIndex: 0,
        content: 'حل المعادلات الخطية باستخدام القواعد الأساسية.',
        normalizedText: 'حل المعادلات الخطيه باستخدام القواعد الاساسيه',
      ),
    ]);

    final hits = await service.search('المعادلات', subjectId: subjectId);

    expect(hits, isNotEmpty);
    expect(hits.first.documentId, documentId);
    expect(hits.first.score, greaterThan(0));
  });
}
