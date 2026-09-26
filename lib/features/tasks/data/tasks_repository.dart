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
    return db
        .into(db.tasks)
        .insert(
          TasksCompanion.insert(
            title: title,
            description: Value(description),
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            dueDate: Value(dueDate),
            priority: Value(priority),
            estimatedMinutes: Value(estimatedMinutes),
          ),
        );
  }

  Future<void> updateTask({
    required int id,
    required String title,
    String? description,
    int? subjectId,
    int? lessonId,
    DateTime? dueDate,
    required int priority,
    required int estimatedMinutes,
  }) async {
    final changed = await (db.update(db.tasks)..where((t) => t.id.equals(id)))
        .write(
          TasksCompanion(
            title: Value(title.trim()),
            description: Value(
              description?.trim().isEmpty == true ? null : description?.trim(),
            ),
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            dueDate: Value(dueDate),
            priority: Value(priority.clamp(1, 3)),
            estimatedMinutes: Value(estimatedMinutes.clamp(5, 600)),
            updatedAt: Value(DateTime.now()),
          ),
        );
    if (changed == 0) throw StateError('المهمة غير موجودة.');
  }

  Future<void> setCompleted(int id, bool completed) {
    return (db.update(db.tasks)..where((table) => table.id.equals(id))).write(
      TasksCompanion(
        completed: Value(completed),
        completedAt: Value(completed ? DateTime.now() : null),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> completeTask(int id) => setCompleted(id, true);

  Future<void> deleteTask(int id) {
    return (db.delete(db.tasks)..where((table) => table.id.equals(id))).go();
  }
}
