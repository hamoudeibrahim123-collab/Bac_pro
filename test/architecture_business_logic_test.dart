import 'package:bac_pro/core/services/ai/ai_engine.dart';
import 'package:bac_pro/core/services/study_intelligence/study_intelligence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('study intelligence', () {
    test('calculates mastery from lesson mastery and target values', () {
      final mastery = StudyIntelligenceService.calculateMastery(
        currentMastery: 75,
        targetMastery: 90,
      );

      expect(mastery, 83);
    });

    test('aggregates study time across focus sessions', () {
      final total = StudyIntelligenceService.aggregateStudyMinutes([
        const StudySessionAggregate(durationMinutes: 30, isFocusSession: true),
        const StudySessionAggregate(durationMinutes: 20, isFocusSession: true),
        const StudySessionAggregate(durationMinutes: 15, isFocusSession: false),
      ]);

      expect(total, 50);
    });

    test('calculates task priority correctly', () {
      final priority = TaskPriorityCalculator.calculate(
        dueInDays: 1,
        estimatedMinutes: 60,
        importance: 4,
      );

      expect(priority, greaterThan(0));
      expect(priority, equals(8));
    });

    test('detects weak subjects based on mastery and effort', () {
      final weakSubjects = WeakSubjectDetector.detect([
        const SubjectSignal(subjectId: 1, mastery: 55, studyMinutes: 30),
        const SubjectSignal(subjectId: 2, mastery: 80, studyMinutes: 70),
        const SubjectSignal(subjectId: 3, mastery: 60, studyMinutes: 10),
      ]);

      expect(weakSubjects.map((s) => s.subjectId), [1, 3]);
    });

    test('builds deterministic recommendations for weak subjects', () {
      final recommendations = StudyRecommendationService.buildRecommendations([
        const SubjectSignal(subjectId: 1, mastery: 55, studyMinutes: 30),
        const SubjectSignal(subjectId: 2, mastery: 82, studyMinutes: 70),
      ]);

      expect(recommendations, isNotEmpty);
      expect(recommendations.first.subjectId, 1);
      expect(recommendations.first.title, contains('رياضيات'));
    });
  });

  group('ai engine', () {
    test(
      'local AI engine returns deterministic prompt-based responses',
      () async {
        final ai = LocalAIEngine();

        final result = await ai.summarize('مادة: اللغة العربية');

        expect(result, isNotEmpty);
        expect(result, contains('اللغة العربية'));

        final question = await ai.generateQuestions('الرياضيات');
        expect(question, isNotEmpty);
      },
    );
  });
}
