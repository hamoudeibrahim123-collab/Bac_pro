import 'package:flutter_test/flutter_test.dart';
import 'package:bac_pro/core/services/study_intelligence/student_learning_report.dart';
import 'package:bac_pro/database/app_database.dart';

void main() {
  test('report prioritizes unresolved mistakes', () {
    final lessons = [
      Lesson(id: 1, subjectId: 1, title: 'ضعيف', mastery: 30, estimatedMinutes: 30, createdAt: DateTime(2026), updatedAt: DateTime(2026)),
      Lesson(id: 2, subjectId: 1, title: 'متقن', mastery: 90, estimatedMinutes: 30, createdAt: DateTime(2026), updatedAt: DateTime(2026)),
    ];
    final mistakes = [
      Mistake(id: 1, questionId: null, subjectId: null, lessonId: null, category: 'حساب', mastery: 20, note: 'خطأ', createdAt: DateTime(2026), updatedAt: DateTime(2026), nextReviewAt: null, repetitions: 0),
    ];
    final report = const StudentLearningReportService().build(
      lessons: lessons,
      mistakes: mistakes,
      attempts: const [],
    );

    expect(report.lessonCount, 2);
    expect(report.masteredLessons, 1);
    expect(report.weakLessons, 1);
    expect(report.openMistakes, 1);
    expect(report.actions.first, contains('الأخطاء المفتوحة'));
  });

  test('report uses finished attempts only for accuracy', () {
    final attempts = [
      ExamAttempt(id: 1, paperId: 1, title: 'منتهي', totalQuestions: 10, answeredQuestions: 10, correctQuestions: 8, startedAt: DateTime(2026), finishedAt: DateTime(2026), durationSeconds: 100),
      ExamAttempt(id: 2, paperId: 1, title: 'مفتوح', totalQuestions: 10, answeredQuestions: 2, correctQuestions: 2, startedAt: DateTime(2026), finishedAt: null, durationSeconds: null),
    ];
    final report = const StudentLearningReportService().build(
      lessons: const [],
      mistakes: const [],
      attempts: attempts,
    );

    expect(report.examAttempts, 1);
    expect(report.examAccuracy, 80);
  });
}
