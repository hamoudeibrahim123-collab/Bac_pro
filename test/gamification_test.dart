import 'package:flutter_test/flutter_test.dart';
import 'package:bac_pro/core/services/gamification/gamification_service.dart';

void main() {
  test('points and level derive from real aggregates', () {
    final s = GamificationService.snapshot(
      studyMinutes: 120,
      completedTasks: 3,
      examAttempts: 2,
      correctAnswers: 10,
      answeredAnswers: 12,
      currentStreak: 4,
      longestStreak: 7,
    );
    expect(s.points, 220);
    expect(s.level, 3);
    expect(s.longestStreak, 7);
    expect(s.accuracy, closeTo(10 / 12, .0001));
  });
  test('streak badges use the historical longest streak', () {
    final s = GamificationService.snapshot(
      studyMinutes: 0,
      completedTasks: 0,
      examAttempts: 0,
      correctAnswers: 0,
      answeredAnswers: 0,
      currentStreak: 1,
      longestStreak: 7,
    );
    expect(GamificationService.badges(s), contains('سلسلة 7 أيام'));
  });
  test('badges remain empty without activity', () {
    final s = GamificationService.snapshot(
      studyMinutes: 0,
      completedTasks: 0,
      examAttempts: 0,
      correctAnswers: 0,
      answeredAnswers: 0,
      currentStreak: 0,
      longestStreak: 0,
    );
    expect(GamificationService.badges(s), isEmpty);
  });
}
