import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/features/curriculum/curriculum_retrieval_service.dart';

void main() {
  test('retrieval filters candidates and ranks phrase matches first', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final subjectId = await db.into(db.subjects).insert(
      SubjectsCompanion.insert(name: 'رياضيات'),
    );
    final otherSubjectId = await db.into(db.subjects).insert(
      SubjectsCompanion.insert(name: 'فيزياء'),
    );
    final documentId = await db.into(db.curriculumDocuments).insert(
      CurriculumDocumentsCompanion.insert(
        subjectId: Value(subjectId),
        title: 'درس المتتاليات',
        fileName: 'sequences.pdf',
        localPath: '/documents/sequences.pdf',
        sha256: List.filled(64, 'a').join(),
      ),
    );
    final otherDocumentId = await db.into(db.curriculumDocuments).insert(
      CurriculumDocumentsCompanion.insert(
        subjectId: Value(otherSubjectId),
        title: 'درس الحركة',
        fileName: 'motion.pdf',
        localPath: '/documents/motion.pdf',
        sha256: List.filled(64, 'b').join(),
      ),
    );

    await db.into(db.curriculumChunks).insert(
      CurriculumChunksCompanion.insert(
        documentId: documentId,
        subjectId: Value(subjectId),
        pageNumber: 1,
        chunkIndex: 0,
        content: 'تعريف المتتاليات، شرح مفهوم الحسابية',
        normalizedText: 'تعريف المتتاليات شرح مفهوم الحسابيه',
      ),
    );
    await db.into(db.curriculumChunks).insert(
      CurriculumChunksCompanion.insert(
        documentId: documentId,
        subjectId: Value(subjectId),
        pageNumber: 2,
        chunkIndex: 1,
        content: 'المتتاليات الحسابية',
        normalizedText: 'المتتاليات الحسابيه',
      ),
    );
    await db.into(db.curriculumChunks).insert(
      CurriculumChunksCompanion.insert(
        documentId: otherDocumentId,
        subjectId: Value(otherSubjectId),
        pageNumber: 1,
        chunkIndex: 0,
        content: 'الحركة المستقيمة',
        normalizedText: 'الحركه المستقيمه',
      ),
    );

    final results = await CurriculumRetrievalService(db).search(
      'المتتاليات الحسابيه',
      subjectId: subjectId,
    );

    expect(results, hasLength(2));
    expect(results.every((hit) => hit.documentId == documentId), isTrue);
    expect(results.first.content, 'المتتاليات الحسابية');
    expect(results.first.score, greaterThan(results.last.score));
  });

  test('retrieval handles empty queries and non-positive limits safely', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final service = CurriculumRetrievalService(db);
    expect(await service.search('   '), isEmpty);
    expect(await service.search('رياضيات', limit: 0), isEmpty);
  });

  test('retrieval caps oversized result requests', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final subjectId = await db.into(db.subjects).insert(
      SubjectsCompanion.insert(name: 'رياضيات'),
    );
    final documentId = await db.into(db.curriculumDocuments).insert(
      CurriculumDocumentsCompanion.insert(
        subjectId: Value(subjectId),
        title: 'الجبر',
        fileName: 'algebra.pdf',
        localPath: '/documents/algebra.pdf',
        sha256: List.filled(64, 'c').join(),
      ),
    );
    for (var i = 0; i < 55; i++) {
      await db.into(db.curriculumChunks).insert(
        CurriculumChunksCompanion.insert(
          documentId: documentId,
          subjectId: Value(subjectId),
          pageNumber: i + 1,
          chunkIndex: i,
          content: 'الجبر والمعادلات',
          normalizedText: 'الجبر والمعادلات',
        ),
      );
    }

    final results = await CurriculumRetrievalService(db).search(
      'الجبر',
      limit: 500,
    );
    expect(results, hasLength(50));
  });
}
