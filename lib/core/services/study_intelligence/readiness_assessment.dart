import '../../../database/app_database.dart';

/// Computes a descriptive readiness indicator only from observed evidence.
/// Missing evidence is excluded rather than treated as a perfect or failed score.
class ReadinessAssessment {
  const ReadinessAssessment._();

  static int? calculate({
    required List<Lesson> lessons,
    required List<Mistake> mistakes,
    required List<Review> reviews,
    required List<ExamAttempt> attempts,
    DateTime? now,
  }) {
    final referenceTime = now ?? DateTime.now();
    final scores = <double>[];

    final lessonsWithMistakeEvidence = mistakes
        .map((mistake) => mistake.lessonId)
        .whereType<int>()
        .toSet();
    final lessonsWithEvidence = lessons.where(
      (lesson) =>
          lesson.mastery > 0 ||
          lessonsWithMistakeEvidence.contains(lesson.id),
    );
    if (lessonsWithEvidence.isNotEmpty) {
      final totalMastery = lessonsWithEvidence.fold<int>(
        0,
        (sum, lesson) => sum + lesson.mastery.clamp(0, 100).toInt(),
      );
      scores.add(totalMastery / lessonsWithEvidence.length);
    }

    if (mistakes.isNotEmpty) {
      final resolved = mistakes.where((mistake) => mistake.mastery >= 80).length;
      scores.add(resolved / mistakes.length * 100);
    }

    final observedReviews = reviews.where(
      (review) =>
          !review.scheduledAt.isAfter(referenceTime) ||
          review.completedAt != null,
    );
    final reviewList = observedReviews.toList(growable: false);
    if (reviewList.isNotEmpty) {
      final completed = reviewList.where((review) => review.completedAt != null).length;
      scores.add(completed / reviewList.length * 100);
    }

    final finishedAttempts = attempts.where(
      (attempt) =>
          attempt.finishedAt != null && attempt.answeredQuestions > 0,
    );
    final answered = finishedAttempts.fold<int>(
      0,
      (sum, attempt) => sum + attempt.answeredQuestions,
    );
    final correct = finishedAttempts.fold<int>(
      0,
      (sum, attempt) => sum + attempt.correctQuestions,
    );
    if (answered > 0) {
      scores.add(correct / answered * 100);
    }

    if (scores.isEmpty) return null;
    return (scores.reduce((a, b) => a + b) / scores.length)
        .round()
        .clamp(0, 100)
        .toInt();
  }
}
