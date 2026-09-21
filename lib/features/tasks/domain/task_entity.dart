class TaskEntity {
  final int id;
  final String title;
  final String? description;
  final int? subjectId;
  final int? lessonId;
  final DateTime? dueDate;
  final int priority;
  final int estimatedMinutes;
  final bool completed;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  const TaskEntity({
    required this.id,
    required this.title,
    this.description,
    this.subjectId,
    this.lessonId,
    this.dueDate,
    required this.priority,
    required this.estimatedMinutes,
    required this.completed,
    this.completedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TaskEntity.fromDatabase(dynamic row) {
    return TaskEntity(
      id: row.id,
      title: row.title,
      description: row.description,
      subjectId: row.subjectId,
      lessonId: row.lessonId,
      dueDate: row.dueDate,
      priority: row.priority,
      estimatedMinutes: row.estimatedMinutes,
      completed: row.completed,
      completedAt: row.completedAt,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}
