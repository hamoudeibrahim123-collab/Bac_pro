import 'package:flutter_test/flutter_test.dart';
import 'package:bac_pro/core/services/study_intelligence/study_intelligence.dart';

void main() {
  test('study minutes only aggregates focus sessions', () {
    final now = DateTime(2026, 9, 24, 10);
    final sessions = [
      StudySessionAggregate(
        durationMinutes: 30,
        isFocusSession: true,
        startedAt: now,
      ),
      StudySessionAggregate(
        durationMinutes: 20,
        isFocusSession: false,
        startedAt: now,
      ),
    ];
    expect(StudyIntelligenceService.aggregateStudyMinutes(sessions), 30);
  });

  test('current streak counts consecutive focus days', () {
    final now = DateTime(2026, 9, 24, 10);
    final sessions = [
      for (var i = 0; i < 3; i++)
        StudySessionAggregate(
          durationMinutes: 25,
          isFocusSession: true,
          startedAt: now.subtract(Duration(days: i)),
        ),
    ];
    expect(StudyIntelligenceService.currentStreak(sessions, now: now), 3);
  });

  test('recommendations respect available time and prioritize weaknesses', () {
    const signals = [
      SubjectSignal(
        subjectId: 1,
        subjectName: 'رياضيات',
        mastery: 40,
        targetMastery: 80,
        studyMinutes: 10,
        lessonCount: 4,
        recentErrors: 3,
        dueReviews: 2,
      ),
      SubjectSignal(
        subjectId: 2,
        subjectName: 'عربي',
        mastery: 75,
        targetMastery: 80,
        studyMinutes: 60,
        lessonCount: 6,
      ),
    ];

    final plan = StudyRecommendationService.buildDailyPlan(
      signals,
      availableMinutes: 30,
    );

    expect(plan.totalMinutes, lessThanOrEqualTo(30));
    expect(plan.items.first.subjectId, 1);
    expect(plan.items.first.action, 'مراجعة متباعدة');
  });

  test('streak continues from yesterday when there is no session today', () {
    final now = DateTime(2026, 9, 24, 10);
    final sessions = [
      StudySessionAggregate(
        durationMinutes: 25,
        isFocusSession: true,
        startedAt: now.subtract(const Duration(days: 1)),
      ),
      StudySessionAggregate(
        durationMinutes: 25,
        isFocusSession: true,
        startedAt: now.subtract(const Duration(days: 2)),
      ),
    ];
    expect(
      StudyIntelligenceService.currentStreak(sessions, now: now),
      2,
    );
  });
}
