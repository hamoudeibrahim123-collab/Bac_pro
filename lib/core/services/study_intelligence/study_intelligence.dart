import 'dart:math' as math;

class StudySessionAggregate {
  final int durationMinutes;
  final bool isFocusSession;
  const StudySessionAggregate({
    required this.durationMinutes,
    required this.isFocusSession,
  });
}

class SubjectSignal {
  final int subjectId;
  final String subjectName;
  final int mastery;
  final int targetMastery;
  final int studyMinutes;
  final int lessonCount;

  const SubjectSignal({
    required this.subjectId,
    required this.subjectName,
    required this.mastery,
    required this.targetMastery,
    required this.studyMinutes,
    required this.lessonCount,
  });
}

class StudyRecommendation {
  final int subjectId;
  final String title;
  final String reason;
  final int recommendedMinutes;
  final int priority;

  const StudyRecommendation({
    required this.subjectId,
    required this.title,
    required this.reason,
    required this.recommendedMinutes,
    required this.priority,
  });
}

class StudyIntelligenceService {
  const StudyIntelligenceService();

  static int calculateMastery({
    required int currentMastery,
    required int targetMastery,
  }) {
    return currentMastery.clamp(0, 100);
  }

  static int aggregateStudyMinutes(List<StudySessionAggregate> sessions) {
    return sessions
        .where((s) => s.isFocusSession)
        .fold<int>(0, (t, s) => t + s.durationMinutes);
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
    final weak = subjects
        .where((s) => s.mastery < s.targetMastery || s.studyMinutes == 0)
        .toList();
    weak.sort(
      (a, b) =>
          (b.targetMastery - b.mastery).compareTo(a.targetMastery - a.mastery),
    );
    return weak;
  }
}

class StudyRecommendationService {
  const StudyRecommendationService();

  static List<StudyRecommendation> buildRecommendations(
    List<SubjectSignal> signals,
  ) {
    return WeakSubjectDetector.detect(signals).map((signal) {
      final gap = (signal.targetMastery - signal.mastery).clamp(0, 100);
      final minutes = math.max(20, math.min(90, 25 + gap ~/ 2));
      final priority = gap >= 30
          ? 5
          : gap >= 15
          ? 4
          : 3;
      return StudyRecommendation(
        subjectId: signal.subjectId,
        title: 'مراجعة ${signal.subjectName}',
        reason: signal.lessonCount == 0
            ? 'المادة جديدة ولم تتم إضافة دروس أو بيانات إتقان بعد.'
            : 'الإتقان ${signal.mastery}% والهدف ${signal.targetMastery}%. الفجوة $gap نقطة.',
        recommendedMinutes: minutes,
        priority: priority,
      );
    }).toList();
  }
}
