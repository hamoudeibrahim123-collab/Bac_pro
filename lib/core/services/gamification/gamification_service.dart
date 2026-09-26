import 'dart:math' as math;

class GamificationSnapshot {
  final int points,
      level,
      currentStreak,
      longestStreak,
      completedTasks,
      studyMinutes,
      examAttempts,
      correctAnswers,
      answeredAnswers;
  const GamificationSnapshot({
    required this.points,
    required this.level,
    required this.currentStreak,
    required this.longestStreak,
    required this.completedTasks,
    required this.studyMinutes,
    required this.examAttempts,
    required this.correctAnswers,
    required this.answeredAnswers,
  });
  int get pointsIntoLevel => points % 100;
  double get levelProgress => pointsIntoLevel / 100;
  double? get accuracy =>
      answeredAnswers == 0 ? null : correctAnswers / answeredAnswers;
}

class GamificationService {
  const GamificationService();
  static int points({
    required int studyMinutes,
    required int completedTasks,
    required int examAttempts,
    required int correctAnswers,
  }) =>
      math.max(0, studyMinutes) +
      math.max(0, completedTasks) * 10 +
      math.max(0, examAttempts) * 25 +
      math.max(0, correctAnswers) * 2;
  static int levelFor(int points) =>
      math.max(1, math.max(0, points) ~/ 100 + 1);
  static GamificationSnapshot snapshot({
    required int studyMinutes,
    required int completedTasks,
    required int examAttempts,
    required int correctAnswers,
    required int answeredAnswers,
    required int currentStreak,
    required int longestStreak,
  }) {
    final total = points(
      studyMinutes: studyMinutes,
      completedTasks: completedTasks,
      examAttempts: examAttempts,
      correctAnswers: correctAnswers,
    );
    return GamificationSnapshot(
      points: total,
      level: levelFor(total),
      currentStreak: math.max(0, currentStreak),
      longestStreak: math.max(currentStreak, longestStreak),
      completedTasks: math.max(0, completedTasks),
      studyMinutes: math.max(0, studyMinutes),
      examAttempts: math.max(0, examAttempts),
      correctAnswers: math.max(0, correctAnswers),
      answeredAnswers: math.max(0, answeredAnswers),
    );
  }

  static List<String> badges(GamificationSnapshot s) => [
    if (s.studyMinutes >= 60) 'أول ساعة دراسة',
    if (s.studyMinutes >= 600) 'دراسة 10 ساعات',
    if (s.completedTasks >= 10) 'منجز المهام',
    if (s.examAttempts >= 3) 'محاكي الامتحانات',
    if (s.longestStreak >= 7) 'سلسلة 7 أيام',
    if (s.longestStreak >= 30) 'سلسلة 30 يومًا',
    if ((s.accuracy ?? 0) >= .8 && s.answeredAnswers >= 20) 'دقة 80%',
  ];
}
