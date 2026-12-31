import 'dart:math' as math;

/// One observed retrieval attempt. Confidence is optional and is measured on
/// a 0..100 scale; it is never treated as correctness.
class LearningAttemptEvidence {
  const LearningAttemptEvidence({
    required this.occurredAt,
    required this.isCorrect,
    required this.difficulty,
    this.responseTimeSeconds = 0,
    this.confidence,
    this.usedHint = false,
  });

  final DateTime occurredAt;
  final bool isCorrect;
  final int difficulty;
  final int responseTimeSeconds;
  final int? confidence;
  final bool usedHint;
}

/// Evidence collected for one concept, ordered neither by caller nor storage.
class ConceptLearningEvidence {
  const ConceptLearningEvidence({
    required this.conceptId,
    required this.attempts,
    this.lastStudiedAt,
  });

  final String conceptId;
  final List<LearningAttemptEvidence> attempts;
  final DateTime? lastStudiedAt;
}

/// A transparent estimate, not a claim that a student's knowledge is known
/// with certainty. Reliability grows with independent observations.
class MasteryEstimate {
  const MasteryEstimate({
    required this.score,
    required this.reliability,
    required this.recentAccuracy,
    required this.confidenceCalibration,
    required this.retention,
    required this.sampleCount,
    required this.lastAttemptAt,
  });

  final int score;
  final int reliability;
  final int recentAccuracy;
  final int? confidenceCalibration;
  final int retention;
  final int sampleCount;
  final DateTime? lastAttemptAt;
}

class LearningIntelligenceEngine {
  const LearningIntelligenceEngine();

  static MasteryEstimate estimateMastery(
    ConceptLearningEvidence evidence, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final attempts = [...evidence.attempts]
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

    if (attempts.isEmpty) {
      return const MasteryEstimate(
        score: 0,
        reliability: 0,
        recentAccuracy: 0,
        confidenceCalibration: null,
        retention: 0,
        sampleCount: 0,
        lastAttemptAt: null,
      );
    }

    final recent = attempts.take(12).toList(growable: false);
    var weightedCorrect = 0.0;
    var totalWeight = 0.0;
    var confidenceError = 0.0;
    var confidenceCount = 0;
    var hintPenalty = 0.0;

    for (final attempt in recent) {
      final ageDays = math.max(
        0,
        current.difference(attempt.occurredAt).inHours / 24,
      );
      final recencyWeight = math.exp(-ageDays / 45);
      final difficultyWeight =
          0.85 + (attempt.difficulty.clamp(1, 5) * 0.075);
      final weight = recencyWeight * difficultyWeight;
      totalWeight += weight;
      if (attempt.isCorrect) weightedCorrect += weight;

      if (attempt.confidence != null) {
        final stated = attempt.confidence!.clamp(0, 100) / 100;
        confidenceError += (stated - (attempt.isCorrect ? 1 : 0)).abs();
        confidenceCount++;
      }
      if (attempt.usedHint) hintPenalty += weight * 0.12;
    }

    final weightedAccuracy =
        totalWeight == 0 ? 0.0 : weightedCorrect / totalWeight;
    final recentAccuracy = recent
        .take(5)
        .where((attempt) => attempt.isCorrect)
        .length /
        math.min(5, recent.length);

    final calibration = confidenceCount == 0
        ? null
        : (100 * (1 - confidenceError / confidenceCount))
            .round()
            .clamp(0, 100);

    final lastAttempt = attempts.first.occurredAt;
    final daysSinceAttempt =
        math.max(0, current.difference(lastAttempt).inHours / 24);
    final successfulStreak = _leadingCorrectStreak(attempts);
    final averageDifficulty = recent.fold<int>(
          0,
          (sum, attempt) =>
              sum + attempt.difficulty.clamp(1, 5).toInt(),
        ) /
        recent.length;
    final stabilityDays =
        2 + successfulStreak * 1.6 + averageDifficulty * 1.2;
    final retention = (100 * math.exp(-daysSinceAttempt / stabilityDays))
        .round()
        .clamp(0, 100)
        .toInt();

    final accuracyScore = weightedAccuracy * 100;
    final recentScore = recentAccuracy * 100;
    final calibrationScore = calibration?.toDouble() ?? accuracyScore;
    final hintAdjusted = (accuracyScore - hintPenalty * 100)
        .clamp(0, 100);
    final score = (hintAdjusted * 0.50 +
            recentScore * 0.20 +
            calibrationScore * 0.10 +
            retention * 0.20)
        .round()
        .clamp(0, 100)
        .toInt();

    final sampleReliability =
        (100 * (1 - math.exp(-attempts.length / 6))).round();
    final freshnessReliability =
        (100 * math.exp(-daysSinceAttempt / 120)).round();
    final reliability =
        (sampleReliability * 0.7 + freshnessReliability * 0.3)
            .round()
            .clamp(0, 100)
            .toInt();

    return MasteryEstimate(
      score: score,
      reliability: reliability,
      recentAccuracy: (recentAccuracy * 100).round(),
      confidenceCalibration: calibration,
      retention: retention,
      sampleCount: attempts.length,
      lastAttemptAt: lastAttempt,
    );
  }

  static int _leadingCorrectStreak(
    List<LearningAttemptEvidence> newestFirst,
  ) {
    var streak = 0;
    for (final attempt in newestFirst) {
      if (!attempt.isCorrect) break;
      streak++;
    }
    return streak;
  }
}

enum StudyAction {
  foundationStudy,
  prerequisiteReview,
  dueReview,
  repairMistakes,
  practice,
  learnConcept,
}

class StudyPrioritySignals {
  const StudyPrioritySignals({
    required this.conceptId,
    required this.title,
    required this.mastery,
    required this.targetMastery,
    this.recentErrorRate = 0,
    this.recentMistakeCount = 0,
    this.dueReviews = 0,
    this.dueTasks = 0,
    this.examErrorRate = 0,
    this.diagnosticScore,

    this.daysUntilExam,
    this.estimatedMinutes = 20,
    this.prerequisitesReady = true,
    this.isUnmetPrerequisite = false,
    this.recentlyStudied = false,
  });

  final String conceptId;
  final String title;
  final int mastery;
  final int targetMastery;
  final double recentErrorRate;
  final int recentMistakeCount;
  final int dueReviews;
  final int dueTasks;
  final double examErrorRate;
  final int? diagnosticScore;
  final int? daysUntilExam;
  final int estimatedMinutes;
  final bool prerequisitesReady;
  final bool isUnmetPrerequisite;
  final bool recentlyStudied;
}

class StudyRecommendationV2 {
  const StudyRecommendationV2({
    required this.conceptId,
    required this.title,
    required this.action,
    required this.minutes,
    required this.priorityScore,
    required this.reason,
  });

  final String conceptId;
  final String title;
  final StudyAction action;
  final int minutes;
  final double priorityScore;
  final String reason;
}

class _RankedConcept {
  const _RankedConcept({
    required this.signal,
    required this.score,
  });

  final StudyPrioritySignals signal;
  final double score;
}

/// Deterministic, explainable ranking with a hard daily time budget.
/// Weights are centralized here so they can later be calibrated from outcomes.
class AdaptivePlanEngine {
  const AdaptivePlanEngine();

  static List<StudyRecommendationV2> build({
    required List<StudyPrioritySignals> concepts,
    required int availableMinutes,
    DateTime? now,
  }) {
    var remaining = availableMinutes.clamp(0, 600).toInt();
    if (remaining < 10 || concepts.isEmpty) return const [];

    final ranked = concepts
        .map((signal) => _RankedConcept(
              signal: signal,
              score: _score(signal),
            ))
        .where((item) => item.score > 0)
        .toList()
      ..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        return byScore != 0
            ? byScore
            : a.signal.conceptId.compareTo(b.signal.conceptId);
      });

    final result = <StudyRecommendationV2>[];
    for (final item in ranked) {
      if (remaining < 10) break;
      final signal = item.signal;
      final desired = signal.estimatedMinutes.clamp(10, 30).toInt();
      final allocated = math.min(desired, remaining).toInt();
      if (allocated < 10) continue;

      final action = signal.diagnosticScore != null &&
              signal.diagnosticScore! < 50
          ? StudyAction.foundationStudy
          : !signal.prerequisitesReady
              ? StudyAction.prerequisiteReview
              : signal.dueReviews > 0
                  ? StudyAction.dueReview
                  : signal.examErrorRate >= 0.5
                      ? StudyAction.practice
                      : signal.recentErrorRate >= 0.35 ||
                              signal.recentMistakeCount > 0
                          ? StudyAction.repairMistakes
                          : StudyAction.learnConcept;
      final reason = _reason(signal, action);
      result.add(StudyRecommendationV2(
        conceptId: signal.conceptId,
        title: signal.title,
        action: action,
        minutes: allocated,
        priorityScore: item.score,
        reason: reason,
      ));
      remaining -= allocated;
    }
    return List.unmodifiable(result);
  }

  static double _score(StudyPrioritySignals signal) {
    final masteryGap =
        (signal.targetMastery - signal.mastery).clamp(0, 100) / 100;
    final errorRate = signal.recentErrorRate.clamp(0.0, 1.0).toDouble();
    final reviewPressure = math.min(signal.dueReviews, 8) / 8;
    final taskPressure = math.min(signal.dueTasks, 6) / 6;
    final mistakePressure = math.min(signal.recentMistakeCount, 6) / 6;
    final examError = signal.examErrorRate.clamp(0.0, 1.0).toDouble();
    final diagnosticPressure = signal.diagnosticScore == null
        ? 0.0
        : (100 - signal.diagnosticScore!.clamp(0, 100)) / 100;
    final examPressure = signal.daysUntilExam == null
        ? 0.0
        : signal.daysUntilExam! <= 0
            ? 1.0
            : (1 / (1 + signal.daysUntilExam! / 14));
    final prerequisitePressure = signal.prerequisitesReady ? 0.0 : 0.25;
    final studyGapPressure = signal.recentlyStudied ? 0.0 : 0.08;

    return masteryGap * 0.30 +
        errorRate * 0.18 +
        mistakePressure * 0.10 +
        reviewPressure * 0.16 +
        taskPressure * 0.06 +
        examError * 0.08 +
        diagnosticPressure * 0.08 +
        examPressure * 0.10 +
        prerequisitePressure +
        (signal.isUnmetPrerequisite ? 0.35 : 0.0) +
        studyGapPressure;
  }

  static String _reason(StudyPrioritySignals signal, StudyAction action) {
    switch (action) {
      case StudyAction.foundationStudy:
        return 'اختبار المستوى: ${signal.diagnosticScore}/100 — نبدأ بتثبيت الأساسيات';
      case StudyAction.prerequisiteReview:
        return 'راجع المتطلبات السابقة أولاً حتى لا تبني مفهوماً جديداً على أساس غير ثابت';
      case StudyAction.dueReview:
        return 'لديك ${signal.dueReviews} مراجعة مستحقة لهذا المفهوم';
      case StudyAction.repairMistakes:
        if (signal.recentMistakeCount > 0) {
          return 'لديك ${signal.recentMistakeCount} أخطاء تحتاج إلى معالجة';
        }
        return 'معدل الأخطاء الحديث ${(signal.recentErrorRate * 100).round()}% ويحتاج معالجة';
      case StudyAction.practice:
        if (signal.examErrorRate >= 0.5) {
          return 'دقة الاختبارات الأخيرة منخفضة وتحتاج تدريباً إضافياً';
        }
        return 'الإتقان الحالي ${signal.mastery}% والهدف ${signal.targetMastery}%';
      case StudyAction.learnConcept:
        return 'المفهوم جاهز للتوسّع والتعلم التالي';
    }
  }
}

class StudyLoadSnapshot {
  const StudyLoadSnapshot({
    required this.minutesLastSevenDays,
    required this.averageMinutesPerDay,
    required this.capacityMinutesPerDay,
    required this.loadRatio,
    required this.suggestBreak,
  });

  final int minutesLastSevenDays;
  final int averageMinutesPerDay;
  final int capacityMinutesPerDay;
  final double loadRatio;
  final bool suggestBreak;
}

class StudyLoadAnalyzer {
  const StudyLoadAnalyzer();

  static StudyLoadSnapshot analyze({
    required List<({DateTime startedAt, int durationMinutes})> sessions,
    required int dailyCapacityMinutes,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final start = current.subtract(const Duration(days: 7));
    final total = sessions
        .where((session) =>
            !session.startedAt.isBefore(start) &&
            !session.startedAt.isAfter(current))
        .fold<int>(
          0,
          (sum, session) =>
              sum + session.durationMinutes.clamp(0, 600).toInt(),
        );
    final capacity = dailyCapacityMinutes.clamp(0, 600).toInt();
    final average = (total / 7).round();
    final ratio = capacity == 0 ? 0.0 : average / capacity;
    return StudyLoadSnapshot(
      minutesLastSevenDays: total,
      averageMinutesPerDay: average,
      capacityMinutesPerDay: capacity,
      loadRatio: ratio,
      suggestBreak: capacity > 0 && ratio > 1.2,
    );
  }
}
