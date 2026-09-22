import 'package:drift/drift.dart';

import '../../../database/app_database.dart';

class PomodoroRepository {
  final AppDatabase db;

  const PomodoroRepository(this.db);

  Future<int> addStudySession({
    int? subjectId,
    int? lessonId,
    required DateTime startedAt,
    DateTime? endedAt,
    required int durationMinutes,
    bool isFocusSession = true,
    String sessionType = 'study',
  }) {
    return db
        .into(db.studySessions)
        .insert(
          StudySessionsCompanion.insert(
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            startedAt: startedAt,
            endedAt: Value(endedAt),
            durationMinutes: durationMinutes,
            isFocusSession: Value(isFocusSession),
            sessionType: Value(sessionType),
          ),
        );
  }
}
