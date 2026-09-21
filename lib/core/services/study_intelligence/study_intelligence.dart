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
  final int mastery;
  final int studyMinutes;

  const SubjectSignal({
    required this.subjectId,
    required this.mastery,
    required this.studyMinutes,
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
    if (targetMastery <= 0) {
      return currentMastery.clamp(0, 100);
    }

    return ((currentMastery / targetMastery) * 100).round();
  }

  static int aggregateStudyMinutes(List<StudySessionAggregate> sessions) {
    return sessions
        .where((session) => session.isFocusSession)
        .fold<int>(0, (total, session) => total + session.durationMinutes);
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
        ((importance * urgency) + (estimatedMinutes ~/ 30) - (dueInDays * 2));
    final normalized = (score / 2).round();
    return normalized.clamp(1, 10);
  }
}

class WeakSubjectDetector {
  const WeakSubjectDetector();

  static List<SubjectSignal> detect(List<SubjectSignal> subjects) {
    final weak = subjects.where((subject) {
      final belowMastery = subject.mastery < 70;
      final lowStudyTime = subject.studyMinutes < 30;
      return belowMastery || lowStudyTime;
    }).toList();

    weak.sort((a, b) => a.subjectId.compareTo(b.subjectId));
    return weak;
  }
}

class StudyRecommendationService {
  const StudyRecommendationService();

  static List<StudyRecommendation> buildRecommendations(
    List<SubjectSignal> signals,
  ) {
    final weakSubjects = WeakSubjectDetector.detect(signals);

    return weakSubjects.map((signal) {
      final subjectName = _subjectName(signal.subjectId);
      final masteryGap = (70 - signal.mastery).clamp(0, 100);
      final minutes = math.max(20, 45 - signal.studyMinutes ~/ 2);
      final priorityScore = (signal.mastery < 60 ? 5 : 3);

      return StudyRecommendation(
        subjectId: signal.subjectId,
        title: 'تدريب $subjectName: ترسيخ الأساسيات',
        reason:
            'مستوى الإتقان الحالي ${signal.mastery}% مع فجوة قدرها $masteryGap نقطة. يوصى بتخصيص جلسة تدريبية مركزة.',
        recommendedMinutes: minutes,
        priority: priorityScore,
      );
    }).toList();
  }

  static String _subjectName(int subjectId) {
    const names = {
      1: 'الرياضيات',
      2: 'العلوم',
      3: 'اللغة العربية',
      4: 'الفيزياء',
      5: 'الكيمياء',
      6: 'الأحياء',
      7: 'التاريخ',
      8: 'الجغرافيا',
    };

    return names[subjectId] ?? 'المادة $subjectId';
  }
}
