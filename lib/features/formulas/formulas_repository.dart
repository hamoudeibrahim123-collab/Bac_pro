import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_provider.dart';

final formulasProvider = StreamProvider<List<Formula>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(
    db.formulas,
  )..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();
});
final formulasRepositoryProvider = Provider<FormulasRepository>(
  (ref) => FormulasRepository(ref.watch(databaseProvider)),
);

class FormulasRepository {
  final AppDatabase db;
  FormulasRepository(this.db);
  Future<int> save({
    int? id,
    int? subjectId,
    int? lessonId,
    required String name,
    required String expression,
    String? description,
  }) async {
    final now = DateTime.now();
    if (name.trim().isEmpty || expression.trim().isEmpty)
      throw ArgumentError('اسم القانون والصيغة مطلوبان.');
    if (id == null)
      return db
          .into(db.formulas)
          .insert(
            FormulasCompanion.insert(
              subjectId: Value(subjectId),
              lessonId: Value(lessonId),
              name: name.trim(),
              expression: expression.trim(),
              description: Value(description?.trim()),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    final changed =
        await (db.update(db.formulas)..where((t) => t.id.equals(id))).write(
          FormulasCompanion(
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            name: Value(name.trim()),
            expression: Value(expression.trim()),
            description: Value(description?.trim()),
            updatedAt: Value(now),
          ),
        );
    if (changed == 0) throw StateError('القانون غير موجود.');
    return id;
  }

  Future<void> delete(int id) =>
      (db.delete(db.formulas)..where((t) => t.id.equals(id))).go();
}
