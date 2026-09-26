import 'package:bac_pro/core/services/ai/ai_engine.dart';
import 'package:bac_pro/features/exams/exam_engine_service.dart';
import 'package:bac_pro/database/app_database.dart';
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

  group('exam engine invariants', () {
    test('clamps requested question counts to available questions', () {
      expect(ExamEngineService.clampQuestionCount(0, 10), 1);
      expect(ExamEngineService.clampQuestionCount(50, 10), 10);
      expect(ExamEngineService.clampQuestionCount(5, 0), 0);
    });

    test('adaptive selection never duplicates questions', () {
      final source = [
        Question(
          id: 1,
          question: 'س1',
          answer: 'أ',
          optionsJson: null,
          explanation: null,
          subjectId: null,
          lessonId: null,
          source: null,
          difficulty: 3,
          createdAt: DateTime(2026, 1, 1),
        ),
        Question(
          id: 2,
          question: 'س2',
          answer: 'ب',
          optionsJson: null,
          explanation: null,
          subjectId: null,
          lessonId: null,
          source: null,
          difficulty: 1,
          createdAt: DateTime(2026, 1, 1),
        ),
        Question(
          id: 3,
          question: 'س3',
          answer: 'ج',
          optionsJson: null,
          explanation: null,
          subjectId: null,
          lessonId: null,
          source: null,
          difficulty: 2,
          createdAt: DateTime(2026, 1, 1),
        ),
      ];

      final selected = ExamEngineService.selectAdaptive(
        source,
        count: 10,
        seed: 42,
      );

      expect(selected, hasLength(3));
      expect(selected.map((q) => q.id).toSet(), hasLength(3));
    });

    test('smart selection prioritizes unresolved mistake questions', () {
      final source = [
        Question(
          id: 1,
          question: 'س1',
          answer: 'أ',
          optionsJson: null,
          explanation: null,
          subjectId: null,
          lessonId: null,
          source: null,
          difficulty: 1,
          createdAt: DateTime(2026, 1, 1),
        ),
        Question(
          id: 2,
          question: 'س2',
          answer: 'ب',
          optionsJson: null,
          explanation: null,
          subjectId: null,
          lessonId: null,
          source: null,
          difficulty: 3,
          createdAt: DateTime(2026, 1, 1),
        ),
        Question(
          id: 3,
          question: 'س3',
          answer: 'ج',
          optionsJson: null,
          explanation: null,
          subjectId: null,
          lessonId: null,
          source: null,
          difficulty: 2,
          createdAt: DateTime(2026, 1, 1),
        ),
      ];

      final selected = ExamEngineService.selectAdaptive(
        source,
        count: 1,
        priorityQuestionIds: {1},
        seed: 99,
      );

      expect(selected.single.id, 1);
    });

    test('score and result invariants are bounded', () {
      expect(
        ExamEngineService.scorePercent(correct: 99, answered: 2, total: 4),
        50,
      );
      expect(
        ExamEngineService.scorePercent(correct: -1, answered: -1, total: 4),
        0,
      );
      expect(
        ExamEngineService.isConsistentResult(correct: 3, answered: 2, total: 5),
        isFalse,
      );
    });
  });

  group('local AI boundary', () {
    test('structured parser accepts an explicit empty result', () {
      expect(AIJsonParser.parseQuestions('[]'), isEmpty);
    });

    test(
      'structured parser ignores malformed items but preserves valid ones',
      () {
        final result = AIJsonParser.parseQuestions(
          '[{"question":"","answer":"x"},{"question":"سؤال","answer":"جواب","difficulty":9}]',
        );
        expect(result, hasLength(1));
        expect(result.first['question'], 'سؤال');
        expect(result.first['difficulty'], 3);
      },
    );

    test('structured parser accepts fenced JSON with surrounding text', () {
      final result = AIJsonParser.parseQuestions(
        'إليك النتيجة:\n' +
            '```json\n'
                '[{"question":"سؤال","answer":"جواب","difficulty":1}]'
                '\n```',
      );
      expect(result, hasLength(1));
      expect(result.first['difficulty'], 1);
    });

    test('structured parser rejects JSON objects instead of arrays', () {
      expect(
        () =>
            AIJsonParser.parseQuestions('{"question":"سؤال","answer":"جواب"}'),
        throwsFormatException,
      );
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
