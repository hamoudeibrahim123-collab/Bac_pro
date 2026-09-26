import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/database_provider.dart';
import '../data/tasks_repository.dart';

final tasksUseCaseProvider = Provider<TasksUseCase>((ref) {
  return TasksUseCase(ref.watch(tasksRepositoryProvider));
});

class TasksUseCase {
  final TasksRepository repository;

  const TasksUseCase(this.repository);

  Future<int> addTask({
    required String title,
    String? description,
    int? subjectId,
    int? lessonId,
    DateTime? dueDate,
    int priority = 2,
    int estimatedMinutes = 30,
  }) {
    return repository.addTask(
      title: title,
      description: description,
      subjectId: subjectId,
      lessonId: lessonId,
      dueDate: dueDate,
      priority: priority,
      estimatedMinutes: estimatedMinutes,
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
  }) {
    return repository.updateTask(
      id: id,
      title: title,
      description: description,
      subjectId: subjectId,
      lessonId: lessonId,
      dueDate: dueDate,
      priority: priority,
      estimatedMinutes: estimatedMinutes,
    );
  }

  Future<void> setCompleted(int id, bool completed) {
    return repository.setCompleted(id, completed);
  }

  Future<void> completeTask(int id) {
    return repository.completeTask(id);
  }

  Future<void> deleteTask(int id) {
    return repository.deleteTask(id);
  }
}
