import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_provider.dart';

final notesProvider = StreamProvider<List<Note>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(
    db.notes,
  )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).watch();
});
final notesRepositoryProvider = Provider<NotesRepository>(
  (ref) => NotesRepository(ref.watch(databaseProvider)),
);

class NotesRepository {
  final AppDatabase db;
  NotesRepository(this.db);
  Future<int> save({
    int? id,
    int? subjectId,
    int? lessonId,
    required String title,
    required String content,
  }) async {
    final now = DateTime.now();
    if (title.trim().isEmpty || content.trim().isEmpty)
      throw ArgumentError('عنوان ومحتوى الملاحظة مطلوبان.');
    if (id == null)
      return db
          .into(db.notes)
          .insert(
            NotesCompanion.insert(
              subjectId: Value(subjectId),
              lessonId: Value(lessonId),
              title: title.trim(),
              content: content.trim(),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    final changed = await (db.update(db.notes)..where((t) => t.id.equals(id)))
        .write(
          NotesCompanion(
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            title: Value(title.trim()),
            content: Value(content.trim()),
            updatedAt: Value(now),
          ),
        );
    if (changed == 0) throw StateError('الملاحظة غير موجودة.');
    return id;
  }

  Future<void> delete(int id) =>
      (db.delete(db.notes)..where((t) => t.id.equals(id))).go();
}
