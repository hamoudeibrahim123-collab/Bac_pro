import 'dart:math' as math;

class StudySessionAggregate {
  final int durationMinutes;
  final bool isFocusSession;
  final DateTime startedAt;

  const StudySessionAggregate({
    required this.durationMinutes,
    required this.isFocusSession,
    required this.startedAt,
  });
}

class SubjectSignal {
  final int subjectId;
  final String subjectName;
  final int mastery;
  final int targetMastery;
  final int studyMinutes;
  final int lessonCount;
  final int recentErrors;
  final int dueReviews;

  const SubjectSignal({
    required this.subjectId,
    required this.subjectName,
    required this.mastery,
    required this.targetMastery,
    required this.studyMinutes,
    required this.lessonCount,
    this.recentErrors = 0,
    this.dueReviews = 0,
  });
}

class StudyRecommendation {
  final int subjectId;
  final String title;
  final String reason;
  final int recommendedMinutes;
  final int priority;
  final String action;

  const StudyRecommendation({
    required this.subjectId,
    required this.title,
    required this.reason,
    required this.recommendedMinutes,
    required this.priority,
    required this.action,
  });
}

class DailyStudyPlan {
  final List<StudyRecommendation> items;
  final int totalMinutes;
  final int availableMinutes;

  const DailyStudyPlan({
    required this.items,
    required this.totalMinutes,
    required this.availableMinutes,
  });

  bool get fitsBudget => totalMinutes <= availableMinutes;
}

class MasteryUpdate {
  final int mastery;
  final int confidence;
  final int nextReviewDays;

  const MasteryUpdate({
    required this.mastery,
    required this.confidence,
    required this.nextReviewDays,
  });
}

class AdaptiveMasteryEngine {
  const AdaptiveMasteryEngine();

  static MasteryUpdate update({
    required int currentMastery,
    required bool correct,
    required int difficulty,
    int responseTimeSeconds = 0,
  }) {
    final mastery = currentMastery.clamp(0, 100);
    final level = difficulty.clamp(1, 5);
    final speedPenalty = responseTimeSeconds > 90 ? 4 : 0;
    final delta = correct ? (4 + level * 2 - speedPenalty) : -(7 + level * 2);
    final next = (mastery + delta).clamp(0, 100);
    final confidence = correct
        ? (60 + next ~/ 3).clamp(0, 100)
        : (35 + next ~/ 4).clamp(0, 100);
    final days = correct ? math.max(1, (next / (level + 1)).round()) : 1;
    return MasteryUpdate(
      mastery: next,
      confidence: confidence,
      nextReviewDays: days,
    );
  }
}

class SpacedReviewScheduler {
  const SpacedReviewScheduler();

  static int nextIntervalDays({
    required int mastery,
    required int consecutiveCorrect,
    required bool recalled,
  }) {
    if (!recalled) return 1;
    final m = mastery.clamp(0, 100);
    final streak = consecutiveCorrect.clamp(0, 12);
    final base = 1 + (m / 20).round();
    final multiplier = 1 + math.min(4, streak) * 0.75;
    return math.max(1, (base * multiplier).round());
  }
}

class StudyIntelligenceService {
  const StudyIntelligenceService();

  static int calculateMastery({
    required int currentMastery,
    required int targetMastery,
  }) {
    return currentMastery.clamp(0, 100);
  }

  static int aggregateStudyMinutes(List<StudySessionAggregate> sessions) =>
      sessions
          .where((s) => s.isFocusSession)
          .fold<int>(0, (total, s) => total + math.max(0, s.durationMinutes));

  static int currentStreak(
    List<StudySessionAggregate> sessions, {
    DateTime? now,
  }) {
    final days = sessions
        .where((s) => s.isFocusSession && s.durationMinutes > 0)
        .map(
          (s) => DateTime(s.startedAt.year, s.startedAt.month, s.startedAt.day),
        )
        .toSet();
    var cursor = now ?? DateTime.now();
    cursor = DateTime(cursor.year, cursor.month, cursor.day);
    if (!days.contains(cursor)) {
      final yesterday = cursor.subtract(const Duration(days: 1));
      if (days.contains(yesterday)) cursor = yesterday;
    }
    var streak = 0;
    while (days.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }
}

class TaskPriorityCalculator {
  const TaskPriorityCalculator();

  static int calculate({
    required int dueInDays,
    required int estimatedMinutes,
    required int importance,
  }) {
    final urgency = (5 - dueInDays).clamp(1, 5);
    final score =
        (importance * urgency) + (estimatedMinutes ~/ 30) - (dueInDays * 2);
    return ((score / 2).round()).clamp(1, 10);
  }
}

class WeakSubjectDetector {
  const WeakSubjectDetector();

  static List<SubjectSignal> detect(List<SubjectSignal> subjects) {
    final weak = [...subjects];
    weak.sort((a, b) {
      final aGap = math.max(0, a.targetMastery - a.mastery);
      final bGap = math.max(0, b.targetMastery - b.mastery);
      final aScore =
          aGap * 3 +
          a.recentErrors * 4 +
          a.dueReviews * 2 +
          (a.studyMinutes == 0 ? 15 : 0);
      final bScore =
          bGap * 3 +
          b.recentErrors * 4 +
          b.dueReviews * 2 +
          (b.studyMinutes == 0 ? 15 : 0);
      return bScore.compareTo(aScore);
    });
    return weak
        .where(
          (s) =>
              s.mastery < s.targetMastery ||
              s.recentErrors > 0 ||
              s.dueReviews > 0 ||
              s.studyMinutes == 0,
        )
        .toList();
  }
}

class StudyRecommendationService {
  const StudyRecommendationService();

  static List<StudyRecommendation> buildRecommendations(
    List<SubjectSignal> signals, {
    int availableMinutes = 60,
  }) {
    var remaining = math.max(0, availableMinutes);
    final result = <StudyRecommendation>[];

    for (final signal in WeakSubjectDetector.detect(signals)) {
      if (remaining <= 0) break;
      final gap = math.max(0, signal.targetMastery - signal.mastery);
      final desired =
          20 + gap ~/ 3 + signal.recentErrors * 3 + signal.dueReviews * 2;
      final minutes = math.min(remaining, math.min(90, math.max(15, desired)));
      final action = signal.dueReviews > 0
          ? 'مراجعة متباعدة'
          : signal.recentErrors > 0
          ? 'إعادة حل الأخطاء'
          : 'تعلم ثم تدريب';
      final reasons = <String>[
        if (gap > 0) 'فجوة إتقان ' + gap.toString() + ' نقطة',
        if (signal.recentErrors > 0)
          signal.recentErrors.toString() + ' أخطاء حديثة',
        if (signal.dueReviews > 0)
          signal.dueReviews.toString() + ' مراجعات مستحقة',
        if (signal.studyMinutes == 0) 'لا توجد دراسة مسجلة مؤخراً',
      ];
      result.add(
        StudyRecommendation(
          subjectId: signal.subjectId,
          title: 'مراجعة ' + signal.subjectName,
          reason: reasons.isEmpty
              ? 'المادة تحتاج تعزيزاً إضافياً.'
              : reasons.join(' • '),
          recommendedMinutes: minutes,
          priority: _priority(gap, signal.recentErrors, signal.dueReviews),
          action: action,
        ),
      );
      remaining -= minutes;
    }
    return result;
  }

  static DailyStudyPlan buildDailyPlan(
    List<SubjectSignal> signals, {
    int availableMinutes = 60,
  }) {
    final items = buildRecommendations(
      signals,
      availableMinutes: availableMinutes,
    );
    return DailyStudyPlan(
      items: items,
      totalMinutes: items.fold(
        0,
        (total, item) => total + item.recommendedMinutes,
      ),
      availableMinutes: math.max(0, availableMinutes),
    );
  }

  static int _priority(int gap, int errors, int reviews) {
    final score = gap + errors * 5 + reviews * 3;
    if (score >= 45) return 5;
    if (score >= 30) return 4;
    if (score >= 15) return 3;
    return 2;
  }
}
