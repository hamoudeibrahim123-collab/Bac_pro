import 'dart:io';

import 'package:drift/drift.dart';

import '../../database/app_database.dart';

class CurriculumRepository {
  CurriculumRepository(this.db);
  final AppDatabase db;

  Stream<List<CurriculumDocument>> watchDocuments() => (db.select(
    db.curriculumDocuments,
  )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).watch();

  Future<int> insertDocument(CurriculumDocumentsCompanion data) =>
      db.into(db.curriculumDocuments).insert(data);

  Future<CurriculumDocument?> findBySha256(String digest) async {
    return (db.select(
      db.curriculumDocuments,
    )..where((t) => t.sha256.equals(digest))).getSingleOrNull();
  }

  Future<void> updateDocument(int id, CurriculumDocumentsCompanion data) async {
    await (db.update(
      db.curriculumDocuments,
    )..where((t) => t.id.equals(id))).write(data);
  }

  Future<void> replaceChunks(
    int documentId,
    List<CurriculumChunksCompanion> chunks,
  ) async {
    await db.transaction(() async {
      await (db.delete(
        db.curriculumChunks,
      )..where((t) => t.documentId.equals(documentId))).go();
      await db.customStatement(
        'DELETE FROM curriculum_search WHERE document_id = ?',
        [Variable.withInt(documentId)],
      );
      if (chunks.isNotEmpty) {
        await db.batch((batch) => batch.insertAll(db.curriculumChunks, chunks));
        await db.customStatement(
          'INSERT INTO curriculum_search (chunk_id, document_id, title, normalized_text) '
          'SELECT c.id, c.document_id, d.title, c.normalized_text '
          'FROM curriculum_chunks c '
          'JOIN curriculum_documents d ON d.id = c.document_id '
          'WHERE c.document_id = ?',
          [Variable.withInt(documentId)],
        );
      }
    });
  }

  Future<void> deleteDocument(int id) async {
    final document = await (db.select(
      db.curriculumDocuments,
    )..where((t) => t.id.equals(id))).getSingleOrNull();

    await db.transaction(() async {
      await (db.delete(
        db.curriculumChunks,
      )..where((t) => t.documentId.equals(id))).go();
      await db.customStatement(
        'DELETE FROM curriculum_search WHERE document_id = ?',
        [Variable.withInt(id)],
      );
      await (db.delete(
        db.curriculumDocuments,
      )..where((t) => t.id.equals(id))).go();
    });

    final localPath = document?.localPath;
    if (localPath != null && localPath.isNotEmpty) {
      final file = File(localPath);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }
}
