import 'package:drift/drift.dart';

import '../../../database/app_database.dart';
import '../../../database/database_provider.dart';

class SubjectsRepository {
  final AppDatabase db;
  const SubjectsRepository(this.db);

  Stream<List<Subject>> watchAll() => (db.select(db.subjects)
        ..orderBy([(t) => OrderingTerm(expression: t.name)]))
      .watch();

  Stream<Subject> watchById(int id) =>
      (db.select(db.subjects)..where((t) => t.id.equals(id))).watchSingle();

  Stream<List<Lesson>> watchLessons(int subjectId) => (db.select(db.lessons)
        ..where((t) => t.subjectId.equals(subjectId))
        ..orderBy([(t) => OrderingTerm(expression: t.createdAt)]))
      .watch();

  Future<int> addSubject({
    required String name,
    String colorHex = '#3157D5',
    String? icon,
    int coefficient = 1,
    int targetMastery = 80,
  }) =>
      db.into(db.subjects).insert(SubjectsCompanion.insert(
        name: name.trim(),
        colorHex: Value(colorHex),
        icon: Value(icon),
        coefficient: Value(coefficient.clamp(1, 10)),
        targetMastery: Value(targetMastery.clamp(0, 100)),
      ));

  Future<void> updateSubject({
    required int id,
    required String name,
    required int coefficient,
    required int targetMastery,
  }) async {
    await (db.update(db.subjects)..where((t) => t.id.equals(id))).write(
      SubjectsCompanion(
        name: Value(name.trim()),
        coefficient: Value(coefficient.clamp(1, 10)),
        targetMastery: Value(targetMastery.clamp(0, 100)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> addLesson({
    required int subjectId,
    required String title,
    String? description,
    int estimatedMinutes = 30,
    int mastery = 0,
  }) =>
      db.into(db.lessons).insert(LessonsCompanion.insert(
        subjectId: subjectId,
        title: title.trim(),
        description: Value(
          description?.trim().isEmpty == true ? null : description?.trim(),
        ),
        estimatedMinutes: Value(estimatedMinutes.clamp(5, 1440)),
        mastery: Value(mastery.clamp(0, 100)),
      ));

  Future<void> updateLesson({
    required int id,
    required String title,
    String? description,
    required int estimatedMinutes,
    required int mastery,
  }) async {
    await (db.update(db.lessons)..where((t) => t.id.equals(id))).write(
      LessonsCompanion(
        title: Value(title.trim()),
        description: Value(
          description?.trim().isEmpty == true ? null : description?.trim(),
        ),
        estimatedMinutes: Value(estimatedMinutes.clamp(5, 1440)),
        mastery: Value(mastery.clamp(0, 100)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteLesson(int id) =>
      (db.delete(db.lessons)..where((t) => t.id.equals(id))).go();

  Future<void> deleteSubject(int id) async {
    await db.transaction(() async {
      await (db.delete(db.lessons)..where((t) => t.subjectId.equals(id))).go();
      await (db.delete(db.subjects)..where((t) => t.id.equals(id))).go();
    });
  }
}
