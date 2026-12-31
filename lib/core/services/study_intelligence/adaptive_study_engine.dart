import '../../../database/app_database.dart';
import 'learning_intelligence_v2.dart';
import 'concept_prerequisite_graph.dart';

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
    this.unmetPrerequisiteLessonIds = const [],
  });

  final int subjectId;
  final int? lessonId;
  final String title;
  final String reason;
  final int minutes;
  final int priority;
  final AdaptiveStudyAction action;
  final List<int> unmetPrerequisiteLessonIds;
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
    Map<int, List<int>> lessonPrerequisites = const {},
    int? branchDiagnosticScore,
    required int availableMinutes,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final signals = <StudyPrioritySignals>[];
    final graph = ConceptPrerequisiteGraph([
      for (final lesson in lessons)
        ConceptNode(
          id: 'lesson:${lesson.id}',
          title: lesson.title,
          mastery: lesson.mastery,
          scopeId: lesson.subjectId.toString(),
          prerequisiteIds: [
            for (final id in lessonPrerequisites[lesson.id] ?? const <int>[])
              'lesson:$id',
          ],
        ),
    ]);
    final prerequisiteIdsToRepair = <String>{
      for (final lesson in lessons)
        ...graph.statusFor('lesson:${lesson.id}').unmetConceptIds,
    };
    final lessonByConceptId = <String, ({Subject subject, Lesson? lesson})>{};

    for (final subject in subjects) {
      final subjectLessons = lessons
          .where((lesson) => lesson.subjectId == subject.id)
          .toList()
        ..sort((a, b) => a.mastery.compareTo(b.mastery));

      final subjectMistakes = mistakes
          .where((mistake) =>
              mistake.subjectId == subject.id && mistake.mastery < 80)
          .toList();
      final subjectTasks = tasks
          .where((task) => !task.completed && task.subjectId == subject.id)
          .toList();
      final subjectExams =
          exams.where((exam) => exam.subjectId == subject.id).toList();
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
      final daysUntilExam = subjectExams
          .where((exam) =>
              exam.examDate != null && !exam.examDate!.isBefore(current))
          .map((exam) => exam.examDate!.difference(current).inDays)
          .fold<int?>(null, (nearest, days) =>
              nearest == null || days < nearest ? days : nearest);
      final diagnosticScore =
          diagnosticScores[subject.id] ?? branchDiagnosticScore;

      if (subjectLessons.isEmpty) {
        final dueMistakeIds = subjectMistakes
            .where((mistake) =>
                mistake.nextReviewAt == null ||
                !mistake.nextReviewAt!.isAfter(current))
            .map((mistake) => mistake.id)
            .toSet();
        final dueReviewMistakeIds = reviews
            .where((review) =>
                review.completedAt == null &&
                !review.scheduledAt.isAfter(current) &&
                review.mistakeId != null &&
                subjectMistakes.any(
                  (mistake) => mistake.id == review.mistakeId,
                ))
            .map((review) => review.mistakeId!)
            .toSet();
        // A due mistake and its linked review represent one obligation.
        final dueReviews =
            dueMistakeIds.union(dueReviewMistakeIds).length;
        final dueTasks = subjectTasks
            .where((task) =>
                task.dueDate == null || !task.dueDate!.isAfter(current))
            .length;
        final mastery = subjectMistakes.isEmpty
            ? 0
            : (subjectMistakes.fold<int>(
                      0,
                      (sum, mistake) => sum + mistake.mastery.clamp(0, 100),
                    ) /
                    subjectMistakes.length)
                .round();
        final signalId = 'subject:${subject.id}';
        signals.add(StudyPrioritySignals(
          conceptId: signalId,
          title: subject.name,
          mastery: mastery,
          targetMastery: subject.targetMastery,
          recentMistakeCount: subjectMistakes.length,
          dueReviews: dueReviews,
          dueTasks: dueTasks,
          examErrorRate: examErrorRate,
          diagnosticScore: diagnosticScore,
          daysUntilExam: daysUntilExam,
          estimatedMinutes: 30,
        ));
        lessonByConceptId[signalId] = (subject: subject, lesson: null);
        continue;
      }

      final weakestLessonId = subjectLessons.first.id;
      for (final lesson in subjectLessons) {
        final lessonMistakes = subjectMistakes
            .where((mistake) => mistake.lessonId == lesson.id)
            .toList();
        final unassignedMistakes = lesson.id == weakestLessonId
            ? subjectMistakes
                .where((mistake) => mistake.lessonId == null)
                .toList()
            : const <Mistake>[];
        final relevantMistakes = [...lessonMistakes, ...unassignedMistakes];
        final dueMistakeIds = relevantMistakes
            .where((mistake) =>
                mistake.nextReviewAt == null ||
                !mistake.nextReviewAt!.isAfter(current))
            .map((mistake) => mistake.id)
            .toSet();
        final mistakeIds =
            relevantMistakes.map((mistake) => mistake.id).toSet();
        final dueReviewMistakeIds = reviews
            .where((review) =>
                review.completedAt == null &&
                !review.scheduledAt.isAfter(current) &&
                review.mistakeId != null &&
                mistakeIds.contains(review.mistakeId))
            .map((review) => review.mistakeId!)
            .toSet();
        final dueReviews =
            dueMistakeIds.union(dueReviewMistakeIds).length;
        final lessonTasks = subjectTasks.where((task) =>
            task.lessonId == lesson.id ||
            (lesson.id == weakestLessonId && task.lessonId == null)).toList();
        final dueTasks = lessonTasks.where((task) =>
            task.dueDate == null || !task.dueDate!.isAfter(current)).length;
        final recentlyStudied = sessions.any((session) =>
            session.lessonId == lesson.id &&
            session.isFocusSession &&
            session.durationMinutes > 0 &&
            !session.startedAt.isBefore(
              current.subtract(const Duration(days: 14)),
            ));
        final signalId = 'lesson:${lesson.id}';
        final prerequisiteStatus = graph.statusFor(signalId);
        // Invalid edges (cross-subject links, cycles, self-links, or duplicate
        // relationships) cannot be repaired by studying this lesson. Keep the
        // dependent lesson out of the plan until its curriculum links are fixed.
        if (prerequisiteStatus.hasInvalidRelationship) continue;
        signals.add(StudyPrioritySignals(
          conceptId: signalId,
          title: lesson.title,
          mastery: lesson.mastery.clamp(0, 100),
          targetMastery: subject.targetMastery,
          recentMistakeCount: relevantMistakes.length,
          dueReviews: dueMistakes + dueReviews,
          dueTasks: dueTasks,
          examErrorRate: examErrorRate,
          diagnosticScore: diagnosticScore,
          daysUntilExam: daysUntilExam,
          estimatedMinutes: lesson.estimatedMinutes,
          recentlyStudied: recentlyStudied,
          prerequisitesReady: prerequisiteStatus.isReady,
          isUnmetPrerequisite: prerequisiteIdsToRepair.contains(signalId),
        ));
        lessonByConceptId[signalId] = (subject: subject, lesson: lesson);
      }
    }

    final recommendations = AdaptivePlanEngine.build(
      concepts: signals,
      availableMinutes: availableMinutes,
      now: current,
    );

    return List.unmodifiable([
      for (var index = 0; index < recommendations.length; index++)
        if (lessonByConceptId[recommendations[index].conceptId] case final target?)
          _toAdaptiveItem(
            recommendation: recommendations[index],
            subjectId: target.subject.id,
            lesson: target.lesson,
            priority: index + 1,
            unmetPrerequisiteLessonIds: target.lesson == null
                ? const []
                : graph.statusFor(recommendations[index].conceptId)
                    .unmetConceptIds
                    .map((id) => int.tryParse(id.replaceFirst('lesson:', '')))
                    .whereType<int>()
                    .toList(growable: false),
          ),
    ]);
  }

  static AdaptiveStudyItem _toAdaptiveItem({
    required StudyRecommendationV2 recommendation,
    required int subjectId,
    required Lesson? lesson,
    required int priority,
    List<int> unmetPrerequisiteLessonIds = const [],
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
      unmetPrerequisiteLessonIds: unmetPrerequisiteLessonIds,
    );
  }
}
