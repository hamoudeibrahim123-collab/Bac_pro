import 'package:bac_pro/core/services/ai/ai_engine.dart';
import 'package:bac_pro/core/services/study_intelligence/study_intelligence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('study intelligence', () {
    test('counts focus minutes only', () {
      final startedAt = DateTime(2026, 9, 24);
      expect(
        StudyIntelligenceService.aggregateStudyMinutes([
          StudySessionAggregate(
            durationMinutes: 30,
            isFocusSession: true,
            startedAt: startedAt,
          ),
          StudySessionAggregate(
            durationMinutes: 15,
            isFocusSession: false,
            startedAt: startedAt,
          ),
          StudySessionAggregate(
            durationMinutes: 20,
            isFocusSession: true,
            startedAt: startedAt,
          ),
        ]),
        50,
      );
    });

    test('detects weak subjects in mastery-gap order', () {
      final weak = WeakSubjectDetector.detect([
        const SubjectSignal(
          subjectId: 1,
          subjectName: 'رياضيات',
          mastery: 55,
          targetMastery: 90,
          studyMinutes: 30,
          lessonCount: 3,
        ),
        const SubjectSignal(
          subjectId: 2,
          subjectName: 'عربي',
          mastery: 80,
          targetMastery: 90,
          studyMinutes: 70,
          lessonCount: 4,
        ),
        const SubjectSignal(
          subjectId: 3,
          subjectName: 'فيزياء',
          mastery: 60,
          targetMastery: 90,
          studyMinutes: 10,
          lessonCount: 2,
        ),
      ]);

      expect(weak.map((item) => item.subjectId), [1, 3, 2]);
    });

    test('builds actionable recommendations', () {
      final result = StudyRecommendationService.buildRecommendations([
        const SubjectSignal(
          subjectId: 1,
          subjectName: 'رياضيات',
          mastery: 55,
          targetMastery: 90,
          studyMinutes: 20,
          lessonCount: 2,
        ),
      ]);

      expect(result, hasLength(1));
      expect(result.first.subjectId, 1);
      expect(result.first.priority, 4);
    });
  });

  group('local AI boundary', () {
    test('structured parser accepts an explicit empty result', () {
      expect(AIJsonParser.parseQuestions('[]'), isEmpty);
    });

    test('structured parser ignores malformed items but preserves valid ones', () {
      final result = AIJsonParser.parseQuestions(
        '[{"question":"","answer":"x"},{"question":"سؤال","answer":"جواب","difficulty":9}]',
      );
      expect(result, hasLength(1));
      expect(result.first['question'], 'سؤال');
      expect(result.first['difficulty'], 3);
    });

    test('structured flashcard parser preserves valid data', () {
      final result = AIJsonParser.parseFlashcards(
        '[{"front":"سؤال","back":"جواب","tags":"مهم","difficulty":3}]',
      );
      expect(result.first['front'], 'سؤال');
      expect(result.first['difficulty'], 3);
    });

    test('prompt clipping keeps bounded input', () {
      final input = List.filled(20000, 'س').join();
      final prompt = AIPromptTemplates.structuredFlashcards(input);
      expect(prompt.length, lessThan(19000));
      expect(prompt, contains('تم اختصار السياق'));
    });
  });
}
