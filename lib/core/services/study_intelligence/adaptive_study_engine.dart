import '../../../database/app_database.dart';
import 'learning_intelligence_v2.dart';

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

  /// Adapts the existing local database models into the new explainable
  /// planner. The public API stays stable for existing screens and tests.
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
    final signals = <StudyPrioritySignals>[];
    final weakestLessons = <int, Lesson?>{};

    for (final subject in subjects) {
      final subjectLessons =
          lessons.where((lesson) => lesson.subjectId == subject.id).toList();
      final mastery = subjectLessons.isEmpty
          ? 0
          : (subjectLessons.fold<int>(
                    0,
                    (sum, lesson) => sum + lesson.mastery.clamp(0, 100).toInt(),
                  ) /
                  subjectLessons.length)
              .round();
      subjectLessons.sort((a, b) => a.mastery.compareTo(b.mastery));
      weakestLessons[subject.id] =
          subjectLessons.isEmpty ? null : subjectLessons.first;

      final subjectMistakes = mistakes
          .where((mistake) =>
              mistake.subjectId == subject.id && mistake.mastery < 80)
          .toList();
      final dueMistakes = subjectMistakes
          .where((mistake) =>
              mistake.nextReviewAt == null ||
              !mistake.nextReviewAt!.isAfter(current))
          .length;
      final dueReviews = reviews.where((review) {
        if (review.completedAt != null ||
            review.scheduledAt.isAfter(current) ||
            review.mistakeId == null) {
          return false;
        }
        return mistakes.any((mistake) =>
            mistake.id == review.mistakeId &&
            mistake.subjectId == subject.id);
      }).length;
      final totalDueReviews = dueMistakes + dueReviews;

      final dueTasks = tasks.where((task) =>
          !task.completed &&
          task.subjectId == subject.id &&
          (task.dueDate == null || !task.dueDate!.isAfter(current))).length;

      final subjectExams = exams
          .where((exam) => exam.subjectId == subject.id)
          .toList();
      final daysUntilExam = subjectExams
          .where((exam) =>
              exam.examDate != null && !exam.examDate!.isBefore(current))
          .map((exam) => exam.examDate!.difference(current).inDays)
          .fold<int?>(null, (nearest, days) =>
              nearest == null || days < nearest ? days : nearest);

      final subjectPaperIds = subjectExams.map((exam) => exam.id).toSet();
      final recentAttempts = examAttempts
          .where((attempt) =>
              attempt.paperId != null &&
              subjectPaperIds.contains(attempt.paperId) &&
              attempt.finishedAt != null &&
              attempt.answeredQuestions > 0)
          .toList()
        ..sort((a, b) => b.finishedAt!.compareTo(a.finishedAt!));
      final latestAttempts = recentAttempts.take(5);
      final answered = latestAttempts.fold<int>(
        0,
        (sum, attempt) => sum + attempt.answeredQuestions,
      );
      final correct = latestAttempts.fold<int>(
        0,
        (sum, attempt) => sum + attempt.correctQuestions,
      );
      final examErrorRate = answered >= 5
          ? (1 - (correct / answered).clamp(0.0, 1.0)).toDouble()
          : 0.0;

      final recentlyStudied = sessions.any((session) =>
          session.subjectId == subject.id &&
          session.isFocusSession &&
          session.durationMinutes > 0 &&
          !session.startedAt.isBefore(
            current.subtract(const Duration(days: 14)),
          ));
      final diagnosticScore =
          diagnosticScores[subject.id] ?? branchDiagnosticScore;
      final effectiveDiagnosticGap = diagnosticScore == null
          ? 0
          : (subject.targetMastery - diagnosticScore).clamp(0, 100);

      final hasUrgentNeed = effectiveDiagnosticGap >= 35 ||
          mastery <= 40 ||
          subjectMistakes.length >= 3 ||
          examErrorRate >= 0.5;
      final estimatedMinutes = hasUrgentNeed
          ? 30
          : totalDueReviews > 0
              ? 20
              : 15;

      signals.add(StudyPrioritySignals(
        conceptId: 'subject:${subject.id}',
        title: subject.name,
        mastery: mastery,
        targetMastery: subject.targetMastery,
        recentMistakeCount: subjectMistakes.length,
        dueReviews: totalDueReviews,
        dueTasks: dueTasks,
        examErrorRate: examErrorRate,
        diagnosticScore: diagnosticScore,
        daysUntilExam: daysUntilExam,
        estimatedMinutes: estimatedMinutes,
        recentlyStudied: recentlyStudied,
      ));
    }

    final recommendations = AdaptivePlanEngine.build(
      concepts: signals,
      availableMinutes: availableMinutes,
      now: current,
    );

    return List.unmodifiable([
      for (var index = 0; index < recommendations.length; index++)
        _toAdaptiveItem(
          recommendation: recommendations[index],
          subjectId: int.parse(
            recommendations[index].conceptId.substring('subject:'.length),
          ),
          lesson: weakestLessons[int.parse(
            recommendations[index].conceptId.substring('subject:'.length),
          )],
          priority: index + 1,
        ),
    ]);
  }

  static AdaptiveStudyItem _toAdaptiveItem({
    required StudyRecommendationV2 recommendation,
    required int subjectId,
    required Lesson? lesson,
    required int priority,
  }) {
    final action = switch (recommendation.action) {
      StudyAction.foundationStudy ||
      StudyAction.prerequisiteReview ||
      StudyAction.learnConcept =>
        AdaptiveStudyAction.focusLesson,
      StudyAction.dueReview => AdaptiveStudyAction.spacedReview,
      StudyAction.repairMistakes => AdaptiveStudyAction.reviewMistakes,
      StudyAction.practice => AdaptiveStudyAction.practiceQuestions,
    };
    return AdaptiveStudyItem(
      subjectId: subjectId,
      lessonId: lesson?.id,
      title: lesson?.title ?? 'مراجعة ${recommendation.title}',
      reason: recommendation.reason,
      minutes: recommendation.minutes,
      priority: priority,
      action: action,
    );
  }
}
