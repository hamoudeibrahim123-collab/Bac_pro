import 'package:drift/drift.dart';

import '../../../database/app_database.dart';

class TasksRepository {
  final AppDatabase db;

  const TasksRepository(this.db);

  Stream<List<Task>> watchAll() {
    return (db.select(db.tasks)..orderBy([
          (table) =>
              OrderingTerm(expression: table.dueDate, mode: OrderingMode.asc),
        ]))
        .watch();
  }

  Future<int> addTask({
    required String title,
    String? description,
    int? subjectId,
    int? lessonId,
    DateTime? dueDate,
    int priority = 2,
    int estimatedMinutes = 30,
  }) {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('عنوان المهمة مطلوب.');
    }
    final safePriority = priority.clamp(1, 5);
    final safeEstimatedMinutes = estimatedMinutes.clamp(1, 1440);
    return db
        .into(db.tasks)
        .insert(
          TasksCompanion.insert(
            title: normalizedTitle,
            description: Value(description?.trim()),
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            dueDate: Value(dueDate),
            priority: Value(safePriority),
            estimatedMinutes: Value(safeEstimatedMinutes),
          ),
        );
  }

  Future<void> completeTask(int id) {
    return (db.update(db.tasks)..where((table) => table.id.equals(id))).write(
      TasksCompanion(
        completed: const Value(true),
        completedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteTask(int id) {
    return (db.delete(db.tasks)..where((table) => table.id.equals(id))).go();
  }
}
