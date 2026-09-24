import 'package:bac_pro/core/services/ai/ai_engine.dart';
import 'package:bac_pro/core/services/study_intelligence/study_intelligence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('study intelligence', () {
    test('keeps measured mastery within valid bounds', () {
      expect(
        StudyIntelligenceService.calculateMastery(
          currentMastery: 75,
          targetMastery: 90,
        ),
        75,
      );
    });

    test('aggregates focus study time only', () {
      final startedAt = DateTime(2026, 9, 24);
      expect(
        StudyIntelligenceService.aggregateStudyMinutes([
          StudySessionAggregate(
            durationMinutes: 30,
            isFocusSession: true,
            startedAt: startedAt,
          ),
          StudySessionAggregate(
            durationMinutes: 20,
            isFocusSession: true,
            startedAt: startedAt,
          ),
          StudySessionAggregate(
            durationMinutes: 15,
            isFocusSession: false,
            startedAt: startedAt,
          ),
        ]),
        50,
      );
    });

    test('detects weak subjects using mastery gap and effort', () {
      final weakSubjects = WeakSubjectDetector.detect([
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
          lessonCount: 5,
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

      expect(weakSubjects.map((s) => s.subjectId), [1, 3, 2]);
    });

    test('builds recommendations from real subject metadata', () {
      final recommendations = StudyRecommendationService.buildRecommendations([
        const SubjectSignal(
          subjectId: 1,
          subjectName: 'رياضيات',
          mastery: 55,
          targetMastery: 90,
          studyMinutes: 30,
          lessonCount: 3,
        ),
      ]);

      expect(recommendations, isNotEmpty);
      expect(recommendations.first.subjectId, 1);
      expect(recommendations.first.title, contains('رياضيات'));
      expect(recommendations.first.recommendedMinutes, greaterThan(0));
    });
  });

  group('AI prompt and parser boundaries', () {
    test('builds a curriculum-grounded prompt', () {
      final prompt = AIPromptTemplates.curriculumAnswer(
        'ما تعريف الدالة؟',
        'الوثيقة 1 - الصفحة 4: تعريف الدالة.',
      );
      expect(prompt, contains('اعتماداً فقط'));
      expect(prompt, contains('الوثيقة 1'));
    });

    test('parses valid structured questions', () {
      final result = AIJsonParser.parseQuestions(
        '[{"question":"ما تعريف الدالة؟","answer":"علاقة","difficulty":2}]',
      );
      expect(result, hasLength(1));
      expect(result.first['answer'], 'علاقة');
    });
  });
}
