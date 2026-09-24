import 'package:flutter_test/flutter_test.dart';
import 'package:bac_pro/core/services/study_intelligence/study_intelligence.dart';

void main() {
  test('correct answers increase mastery and schedule a future review', () {
    final update = AdaptiveMasteryEngine.update(
      currentMastery: 40,
      correct: true,
      difficulty: 3,
      responseTimeSeconds: 30,
    );
    expect(update.mastery, greaterThan(40));
    expect(update.mastery, lessThanOrEqualTo(100));
    expect(update.nextReviewDays, greaterThanOrEqualTo(1));
  });

  test('incorrect answers reduce mastery and force near-term review', () {
    final update = AdaptiveMasteryEngine.update(
      currentMastery: 70,
      correct: false,
      difficulty: 4,
    );
    expect(update.mastery, lessThan(70));
    expect(update.nextReviewDays, 1);
  });

  test('failed recall always returns to first review interval', () {
    expect(
      SpacedReviewScheduler.nextIntervalDays(
        mastery: 90,
        consecutiveCorrect: 8,
        recalled: false,
      ),
      1,
    );
  });

  test('successful recall interval grows with mastery and streak', () {
    final short = SpacedReviewScheduler.nextIntervalDays(
      mastery: 40,
      consecutiveCorrect: 1,
      recalled: true,
    );
    final long = SpacedReviewScheduler.nextIntervalDays(
      mastery: 85,
      consecutiveCorrect: 5,
      recalled: true,
    );
    expect(long, greaterThan(short));
  });
}
