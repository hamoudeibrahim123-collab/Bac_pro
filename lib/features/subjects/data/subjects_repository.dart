import 'package:drift/drift.dart';

import '../../../database/app_database.dart';

class SubjectsRepository {
  final AppDatabase db;

  const SubjectsRepository(this.db);

  Future<void> updateSubject({
    required int id,
    required String name,
    required int coefficient,
    required int targetMastery,
  }) async {
    final n = name.trim();
    if (n.isEmpty) throw ArgumentError('اسم المادة مطلوب.');
    await (db.update(db.subjects)..where((t) => t.id.equals(id))).write(
      SubjectsCompanion(
        name: Value(n),
        coefficient: Value(coefficient.clamp(1, 100)),
        targetMastery: Value(targetMastery.clamp(0, 100)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> addLesson({
    required int subjectId,
    required String title,
    int estimatedMinutes = 30,
  }) {
    final t = title.trim();
    if (t.isEmpty) throw ArgumentError('عنوان الدرس مطلوب.');
    return db
        .into(db.lessons)
        .insert(
          LessonsCompanion.insert(
            subjectId: subjectId,
            title: t,
            estimatedMinutes: Value(estimatedMinutes.clamp(1, 1440)),
          ),
        );
  }

  Stream<List<Subject>> watchAll() {
    return (db.select(
      db.subjects,
    )..orderBy([(table) => OrderingTerm(expression: table.name)])).watch();
  }

  Future<int> addSubject({
    required String name,
    String colorHex = '#3157D5',
    String? icon,
    int coefficient = 1,
    int targetMastery = 80,
  }) {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError('اسم المادة مطلوب.');
    }
    final safeCoefficient = coefficient.clamp(1, 20);
    final safeTargetMastery = targetMastery.clamp(0, 100);
    return db
        .into(db.subjects)
        .insert(
          SubjectsCompanion.insert(
            name: normalizedName,
            colorHex: Value(
              colorHex.trim().isEmpty ? '#3157D5' : colorHex.trim(),
            ),
            icon: Value(icon),
            coefficient: Value(safeCoefficient),
            targetMastery: Value(safeTargetMastery),
          ),
        );
  }
}
