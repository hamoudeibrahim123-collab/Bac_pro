import '../../../database/app_database.dart';

enum AdaptiveStudyAction { reviewMistakes, spacedReview, practiceQuestions, focusLesson }

class AdaptiveStudyItem {
  const AdaptiveStudyItem({
    required this.subjectId,
    this.lessonId,
    required this.title,
    required this.reason,
    required this.minutes,
    required this.priority,
    required this.action,
  });

  final int subjectId;
  final int? lessonId;
  final String title;
  final String reason;
  final int minutes;
  final int priority;
  final AdaptiveStudyAction action;
}

class AdaptiveStudyEngine {
  const AdaptiveStudyEngine();

  static List<AdaptiveStudyItem> build({
    required List<Subject> subjects,
    required List<Lesson> lessons,
    required List<Mistake> mistakes,
    required List<StudySession> sessions,
    List<Task> tasks = const [],
    List<Review> reviews = const [],
    List<ExamPaper> exams = const [],
    List<ExamAttempt> examAttempts = const [],
    Map<int, int> diagnosticScores = const {},
    int? branchDiagnosticScore,
    required int availableMinutes,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final result = <AdaptiveStudyItem>[];
    final candidates = <_Candidate>[];

    for (final subject in subjects) {
      final subjectLessons = lessons.where((l) => l.subjectId == subject.id).toList();
      final mastery = subjectLessons.isEmpty
          ? 0
          : (subjectLessons.fold<int>(0, (sum, l) => sum + l.mastery) /
                  subjectLessons.length)
              .round();
      final subjectMistakes = mistakes
          .where((m) => m.subjectId == subject.id && m.mastery < 80)
          .toList();
      final dueMistakeIds = subjectMistakes
          .where(
            (m) => m.nextReviewAt == null || !m.nextReviewAt!.isAfter(current),
          )
          .map((m) => m.id)
          .toSet();
      final dueReviewMistakeIds = reviews
          .where(
            (r) =>
                r.completedAt == null &&
                !r.scheduledAt.isAfter(current) &&
                r.mistakeId != null &&
                mistakes.any(
                  (m) => m.id == r.mistakeId && m.subjectId == subject.id,
                ),
          )
          .map((r) => r.mistakeId!)
          .toSet();
      // A mistake and its scheduled review are one learning obligation.
      final dueReviewCount =
          dueMistakeIds.union(dueReviewMistakeIds).length;
      final dueTasks = tasks.where(
        (t) =>
            !t.completed &&
            t.subjectId == subject.id &&
            (t.dueDate == null || !t.dueDate!.isAfter(current)),
      ).length;
      final studyMinutes = sessions
          .where((s) => s.subjectId == subject.id && s.isFocusSession)
          .fold<int>(0, (sum, s) => sum + s.durationMinutes);
      final examPressure = exams.where(
        (e) =>
            e.subjectId == subject.id &&
            e.examDate != null &&
            e.examDate!.isAfter(current),
      ).fold<int>(0, (score, e) {
        final days = e.examDate!.difference(current).inDays + 1;
        return score + (days <= 7 ? 30 : days <= 21 ? 15 : 0);
      });

      final subjectPaperIds = exams
          .where((e) => e.subjectId == subject.id)
          .map((e) => e.id)
          .toSet();
      final subjectAttempts = examAttempts
          .where(
            (attempt) =>
                attempt.paperId != null &&
                subjectPaperIds.contains(attempt.paperId) &&
                attempt.finishedAt != null &&
                attempt.answeredQuestions > 0,
          )
          .toList()
        ..sort(
          (a, b) => b.finishedAt!.compareTo(a.finishedAt!),
        );
      final recentAttempts = subjectAttempts.take(5);
      final answered = recentAttempts.fold<int>(
        0,
        (sum, attempt) => sum + attempt.answeredQuestions,
      );
      final correct = recentAttempts.fold<int>(
        0,
        (sum, attempt) => sum + attempt.correctQuestions,
      );
      final examAccuracyPenalty = answered >= 5
          ? (((1 - (correct / answered).clamp(0, 1)) * 30).round())
          : 0;
      final recentStudy = sessions.where(
        (s) =>
            s.subjectId == subject.id &&
            s.isFocusSession &&
            !s.startedAt.isBefore(
              current.subtract(const Duration(days: 14)),
            ),
      ).fold<int>(0, (sum, s) => sum + s.durationMinutes);

      final diagnosticScore = diagnosticScores[subject.id];
      final diagnosticGap = diagnosticScore == null
          ? (branchDiagnosticScore == null ? 0 : (subject.targetMastery - branchDiagnosticScore).clamp(0, 100))
          : (subject.targetMastery - diagnosticScore).clamp(0, 100);
      final gap = (subject.targetMastery - mastery).clamp(0, 100);
      final score = gap * 2 +
          subjectMistakes.length * 8 +
          dueReviewCount * 7 +
          dueTasks * 4 +
          examPressure +
          examAccuracyPenalty +
          (recentStudy == 0 ? 15 : 0) +
          (studyMinutes == 0 ? 20 : 0) +
          diagnosticGap * 2;
      if (score <= 0) continue;

      subjectLessons.sort((a, b) => a.mastery.compareTo(b.mastery));
      candidates.add(
        _Candidate(
          subject: subject,
          weakestLesson: subjectLessons.isEmpty ? null : subjectLessons.first,
          score: score,
          mistakeCount: subjectMistakes.length,
          dueReviews: dueReviewCount,
          gap: gap,
          examAccuracyPenalty: examAccuracyPenalty,
        ),
      );
    }

    candidates.sort((a, b) => b.score.compareTo(a.score));

    var left = availableMinutes.clamp(0, 600);
    for (final candidate in candidates) {
      if (left <= 0) break;
      final diagnosticScore = diagnosticScores[candidate.subject.id];
      final effectiveDiagnosticScore = diagnosticScore ?? branchDiagnosticScore;
      final minutes = ((effectiveDiagnosticScore != null && effectiveDiagnosticScore < 50) || candidate.gap >= 35 ||
              candidate.mistakeCount >= 3 ||
              candidate.examAccuracyPenalty >= 15)
          ? 30
          : candidate.dueReviews > 0
              ? 20
              : 15;
      final allocated = minutes.clamp(10, left);
      final action = effectiveDiagnosticScore != null && effectiveDiagnosticScore < 50
          ? AdaptiveStudyAction.focusLesson
          : candidate.examAccuracyPenalty >= 15
              ? AdaptiveStudyAction.practiceQuestions
              : candidate.dueReviews > 0
                  ? AdaptiveStudyAction.spacedReview
                  : candidate.mistakeCount > 0
                      ? AdaptiveStudyAction.reviewMistakes
                      : AdaptiveStudyAction.focusLesson;
      final reason = effectiveDiagnosticScore != null && effectiveDiagnosticScore < 50
          ? 'اختبار المستوى: $effectiveDiagnosticScore/100 — نبدأ من الأساسيات قبل التدريب المتقدم'
          : candidate.examAccuracyPenalty >= 15
          ? 'دقة الاختبارات الأخيرة منخفضة وتحتاج تدريباً إضافياً'
          : candidate.dueReviews > 0
              ? 'لديك ${candidate.dueReviews} مراجعة مستحقة'
              : candidate.mistakeCount > 0
                  ? 'لديك ${candidate.mistakeCount} أخطاء تحتاج تثبيتاً'
                  : 'فجوة الإتقان عن الهدف ${candidate.gap}%';
      result.add(
        AdaptiveStudyItem(
          subjectId: candidate.subject.id,
          lessonId: candidate.weakestLesson?.id,
          title: candidate.weakestLesson?.title ?? 'مراجعة ${candidate.subject.name}',
          reason: reason,
          minutes: allocated,
          priority: result.length + 1,
          action: action,
        ),
      );
      left -= allocated;
    }

    return result;
  }
}

class _Candidate {
  const _Candidate({
    required this.subject,
    required this.weakestLesson,
    required this.score,
    required this.mistakeCount,
    required this.dueReviews,
    required this.gap,
    required this.examAccuracyPenalty,
  });

  final Subject subject;
  final Lesson? weakestLesson;
  final int score;
  final int mistakeCount;
  final int dueReviews;
  final int gap;
  final int examAccuracyPenalty;
}
