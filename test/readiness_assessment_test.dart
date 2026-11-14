import 'package:flutter_test/flutter_test.dart';

import 'package:bac_pro/core/services/study_intelligence/readiness_assessment.dart';
import 'package:bac_pro/database/app_database.dart';

final _date = DateTime(2026, 11, 14);

Lesson _lesson(int id, int mastery) => Lesson(
      id: id,
      subjectId: 1,
      title: 'درس $id',
      description: null,
      mastery: mastery,
      estimatedMinutes: 30,
      createdAt: _date,
      updatedAt: _date,
    );

Mistake _mistake({required int lessonId, required int mastery}) => Mistake(
      id: lessonId,
      questionId: null,
      subjectId: 1,
      lessonId: lessonId,
      category: 'understanding',
      note: null,
      repetitions: 1,
      mastery: mastery,
      nextReviewAt: null,
      createdAt: _date,
      updatedAt: _date,
    );

ExamAttempt _examAttempt({required int answered, required int correct}) =>
    ExamAttempt(
      id: 1,
      paperId: null,
      title: 'محاولة اختبار',
      totalQuestions: answered,
      answeredQuestions: answered,
      correctQuestions: correct,
      durationSeconds: 600,
      startedAt: _date,
      finishedAt: _date.add(const Duration(minutes: 10)),
    );

void main() {
  group('ReadinessAssessment', () {
    test('returns no score when the app has no learning evidence', () {
      expect(
        ReadinessAssessment.calculate(
          lessons: [_lesson(1, 0), _lesson(2, 0)],
          mistakes: const [],
          reviews: const [],
          attempts: const [],
          now: _date,
        ),
        isNull,
      );
    });

    test('excludes untouched lessons from the mastery denominator', () {
      final score = ReadinessAssessment.calculate(
        lessons: [_lesson(1, 70), _lesson(2, 0), _lesson(3, 0)],
        mistakes: const [],
        reviews: const [],
        attempts: const [],
        now: _date,
      );
      expect(score, 70);
    });

    test('does not award a perfect mistake score when there are no mistakes', () {
      final score = ReadinessAssessment.calculate(
        lessons: [_lesson(1, 70)],
        mistakes: const [],
        reviews: const [],
        attempts: const [],
        now: _date,
      );
      expect(score, 70);
    });

    test('counts a zero-mastery lesson when a recorded mistake proves evidence', () {
      final score = ReadinessAssessment.calculate(
        lessons: [_lesson(1, 0)],
        mistakes: [_mistake(lessonId: 1, mastery: 0)],
        reviews: const [],
        attempts: const [],
        now: _date,
      );
      expect(score, 0);
    });

    test('can calculate readiness from a completed exam without lesson data', () {
      final score = ReadinessAssessment.calculate(
        lessons: const [],
        mistakes: const [],
        reviews: const [],
        attempts: [_examAttempt(answered: 10, correct: 8)],
        now: _date,
      );
      expect(score, 80);
    });
  });
}
