class PomodoroSession {
  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationMinutes;
  final bool isFocusSession;
  final String sessionType;

  const PomodoroSession({
    required this.startedAt,
    this.endedAt,
    required this.durationMinutes,
    required this.isFocusSession,
    required this.sessionType,
  });
}
