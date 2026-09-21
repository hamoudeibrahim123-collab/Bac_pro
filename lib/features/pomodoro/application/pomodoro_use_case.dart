import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/database_provider.dart';
import '../data/pomodoro_repository.dart';

final pomodoroUseCaseProvider = Provider<PomodoroUseCase>((ref) {
  return PomodoroUseCase(ref.watch(pomodoroRepositoryProvider));
});

class PomodoroUseCase {
  final PomodoroRepository repository;

  const PomodoroUseCase(this.repository);

  Future<int> completeFocusSession({
    int? subjectId,
    int? lessonId,
    required DateTime startedAt,
    DateTime? endedAt,
    required int durationMinutes,
  }) {
    return repository.addStudySession(
      subjectId: subjectId,
      lessonId: lessonId,
      startedAt: startedAt,
      endedAt: endedAt,
      durationMinutes: durationMinutes,
      isFocusSession: true,
      sessionType: 'pomodoro',
    );
  }
}
