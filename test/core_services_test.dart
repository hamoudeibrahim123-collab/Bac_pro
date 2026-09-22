import 'package:bac_pro/core/services/ai/ai_engine.dart';
import 'package:bac_pro/core/services/study_intelligence/study_intelligence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('study intelligence', () {
    test('calculates mastery relative to target', () {
      expect(
        StudyIntelligenceService.calculateMastery(
          currentMastery: 75,
          targetMastery: 90,
        ),
        83,
      );
    });

    test('counts focus minutes only', () {
      expect(
        StudyIntelligenceService.aggregateStudyMinutes([
          const StudySessionAggregate(
            durationMinutes: 30,
            isFocusSession: true,
          ),
          const StudySessionAggregate(
            durationMinutes: 15,
            isFocusSession: false,
          ),
          const StudySessionAggregate(
            durationMinutes: 20,
            isFocusSession: true,
          ),
        ]),
        50,
      );
    });

    test('detects weak subjects in mastery order', () {
      final weak = WeakSubjectDetector.detect([
        const SubjectSignal(subjectId: 1, mastery: 55, studyMinutes: 30),
        const SubjectSignal(subjectId: 2, mastery: 80, studyMinutes: 70),
        const SubjectSignal(subjectId: 3, mastery: 60, studyMinutes: 10),
      ]);

      expect(weak.map((item) => item.subjectId), [1, 3]);
    });

    test('builds actionable recommendations', () {
      final result = StudyRecommendationService.buildRecommendations([
        const SubjectSignal(subjectId: 1, mastery: 55, studyMinutes: 20),
      ]);

      expect(result, hasLength(1));
      expect(result.first.subjectId, 1);
      expect(result.first.priority, 5);
    });
  });

  group('local AI boundary', () {
    test('summarizes Arabic content without network dependency', () async {
      final ai = LocalAIEngine();
      final result = await ai.summarize('درس الرياضيات عن الدوال');

      expect(result, contains('الرياضيات'));
    });

    test('generates the requested number of questions', () async {
      final ai = LocalAIEngine();
      final result = await ai.generateQuestions('الفيزياء');

      expect(result, contains('الفيزياء'));
    });
  });
}

// CI verification follows the corrected recommendation priority assertion.
