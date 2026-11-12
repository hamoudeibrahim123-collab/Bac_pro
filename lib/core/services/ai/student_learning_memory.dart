import 'package:drift/drift.dart';

import '../../../database/app_database.dart';

/// Builds fresh AI context from durable local records; preferences are not
/// treated as a source of truth for learning progress.
class StudentLearningMemory {
  const StudentLearningMemory._();

  static Future<String> context({
    required AppDatabase db,
    required List<Lesson> lessons,
    required List<Mistake> mistakes,
    required List<ExamAttempt> attempts,
    DateTime? now,
  }) async {
    final current = now ?? DateTime.now();
    final weakLessons = lessons.where((lesson) => lesson.mastery < 60).toList()
      ..sort((a, b) => a.mastery.compareTo(b.mastery));
    final mastered = lessons.where((lesson) => lesson.mastery >= 80).length;
    final openMistakes = mistakes.where((mistake) => mistake.mastery < 80).toList();
    final dueMistakes = openMistakes.where((mistake) =>
        mistake.nextReviewAt == null || !mistake.nextReviewAt!.isAfter(current)).length;

    final reviews = await db.select(db.reviews).get();
    final pendingReviews = reviews.where((review) =>
        review.completedAt == null && !review.scheduledAt.isAfter(current)).length;

    final recentAttempts = attempts
        .where((attempt) =>
            attempt.finishedAt != null &&
            attempt.answeredQuestions > 0 &&
            !attempt.finishedAt!.isBefore(current.subtract(const Duration(days: 45))))
        .toList()
      ..sort((a, b) => b.finishedAt!.compareTo(a.finishedAt!));
    final recent = recentAttempts.take(8).toList();
    final answered = recent.fold<int>(0, (sum, attempt) => sum + attempt.answeredQuestions);
    final correct = recent.fold<int>(0, (sum, attempt) => sum + attempt.correctQuestions);
    final accuracy = answered == 0 ? null : (correct / answered * 100).round();

    final sessions = await (db.select(db.studySessions)
          ..where((session) => session.startedAt.isBiggerOrEqualValue(
                current.subtract(const Duration(days: 7)),
              )))
        .get();
    final focusedSessions = sessions.where((session) => session.isFocusSession).toList();
    final focusedMinutes = focusedSessions.fold<int>(
      0, (sum, session) => sum + session.durationMinutes,
    );
    final activeDays = sessions.map((session) => DateTime(
      session.startedAt.year, session.startedAt.month, session.startedAt.day,
    )).toSet().length;

    final lines = <String>[
      'حالة الطالب مبنية على سجلات محلية محفوظة، وليست تقديراً نفسياً أو تشخيصاً.',
      'عدد الدروس: ${lessons.length}؛ المتقنة (80% فأكثر): $mastered؛ الضعيفة (أقل من 60%): ${weakLessons.length}.',
      'الأخطاء غير المتقنة: ${openMistakes.length}؛ المستحقة للمراجعة الآن: $dueMistakes؛ المراجعات المتأخرة: $pendingReviews.',
      'محاولات الامتحان المكتملة خلال آخر 45 يوماً: ${recent.length}؛ الإجابات: $answered؛ الصحيحة: $correct؛ الدقة: ${accuracy == null ? 'لا توجد بيانات كافية' : '$accuracy%'}.',
      'جلسات التركيز خلال آخر 7 أيام: ${focusedSessions.length}؛ دقائق التركيز المسجلة: $focusedMinutes؛ أيام النشاط المسجلة: $activeDays.',
    ];

    if (weakLessons.isNotEmpty) {
      lines.add('أضعف الدروس المسجلة (حتى 5):');
      for (final lesson in weakLessons.take(5)) {
        lines.add('- ${lesson.title}: إتقان ${lesson.mastery.clamp(0, 100)}%.');
      }
    }
    final recentMistakes = openMistakes.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    if (recentMistakes.isNotEmpty) {
      lines.add('آخر الأخطاء المفتوحة (حتى 5):');
      for (final mistake in recentMistakes.take(5)) {
        final matchingLessons = lessons.where((item) => item.id == mistake.lessonId);
        final lessonName = matchingLessons.isEmpty ? 'درس غير محدد' : matchingLessons.first.title;
        lines.add('- $lessonName؛ نوع الخطأ: ${mistake.category}؛ الإتقان: ${mistake.mastery.clamp(0, 100)}%.');
      }
    }

    return 'السياق التعليمي الحالي للطالب:\n${lines.join('\n')}\n\n'
        'استخدم هذه البيانات لتكييف مستوى الشرح والخطوات والتمارين. '
        'لا تستنتج قدرات أو ظروفاً شخصية غير مسجلة، ولا تعتبر غياب البيانات دليلاً على ضعف الطالب.';
  }
}
