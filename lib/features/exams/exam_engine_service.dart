import 'dart:math' as math;

import '../../database/app_database.dart';

class ExamSelectionResult {
  final List<Question> questions;
  const ExamSelectionResult(this.questions);
}

class ExamBlueprint {
  final int totalQuestions;
  final int priorityQuestions;
  final int mediumQuestions;
  final int hardQuestions;
  final int easyQuestions;
  final int durationMinutes;

  const ExamBlueprint({
    required this.totalQuestions,
    required this.priorityQuestions,
    required this.mediumQuestions,
    required this.hardQuestions,
    required this.easyQuestions,
    required this.durationMinutes,
  });
}

class ExamEngineService {
  const ExamEngineService();

  static int clampQuestionCount(int requested, int available) {
    if (available <= 0) return 0;
    return math.min(math.max(1, requested), available).toInt();
  }

  static ExamBlueprint buildBlueprint({
    required int totalQuestions,
    int priorityCount = 0,
    int? availableMinutes,
  }) {
    final total = totalQuestions.clamp(0, 200);
    if (total == 0) {
      return const ExamBlueprint(
        totalQuestions: 0,
        priorityQuestions: 0,
        mediumQuestions: 0,
        hardQuestions: 0,
        easyQuestions: 0,
        durationMinutes: 0,
      );
    }
    final priority = math.min(
      priorityCount.clamp(0, total),
      (total * 0.4).round(),
    );
    final remaining = total - priority;
    final hard = (remaining * 0.35).round();
    final easy = (remaining * 0.25).round();
    final medium = remaining - hard - easy;
    final duration = (availableMinutes ?? math.max(15, (total * 2.5).ceil()))
        .clamp(15, 480);
    return ExamBlueprint(
      totalQuestions: total,
      priorityQuestions: priority,
      mediumQuestions: medium,
      hardQuestions: hard,
      easyQuestions: easy,
      durationMinutes: duration,
    );
  }

  static List<Question> selectAdaptive(
    List<Question> source, {
    required int count,
    int seed = 0,
    Set<int> priorityQuestionIds = const <int>{},
  }) {
    if (source.isEmpty || count <= 0) return const [];
    final unique = <int, Question>{
      for (final question in source) question.id: question,
    }.values.toList();
    if (unique.isEmpty) return const [];

    final target = clampQuestionCount(count, unique.length);
    final priority = unique
        .where((q) => priorityQuestionIds.contains(q.id))
        .toList();
    final hard = unique
        .where((q) => q.difficulty >= 2 && !priorityQuestionIds.contains(q.id))
        .toList();
    final easy = unique
        .where((q) => q.difficulty < 2 && !priorityQuestionIds.contains(q.id))
        .toList();
    final ordered = <Question>[];
    final offset = (seed.abs() % math.max(1, unique.length)).toInt();

    void addRound(List<Question> pool) {
      for (var i = 0; i < pool.length && ordered.length < target; i++) {
        final item = pool[(i + offset) % pool.length];
        if (!ordered.any((q) => q.id == item.id)) ordered.add(item);
      }
    }

    addRound(priority);
    addRound(hard);
    addRound(easy);
    addRound(unique);

    return ordered.take(target).toList(growable: false);
  }

  static List<Question> selectAdaptiveWithBlueprint(
    List<Question> source, {
    required ExamBlueprint blueprint,
    required int seed,
    Set<int> priorityQuestionIds = const <int>{},
  }) {
    if (source.isEmpty || blueprint.totalQuestions <= 0) return const [];

    final unique = <int, Question>{
      for (final question in source) question.id: question,
    }.values.toList();
    final target = clampQuestionCount(blueprint.totalQuestions, unique.length);
    final offset = (seed.abs() % math.max(1, unique.length)).toInt();
    final used = <int>{};
    final result = <Question>[];

    List<Question> poolFor(bool Function(Question) predicate) =>
        unique.where((q) => !used.contains(q.id) && predicate(q)).toList();

    void takeFrom(List<Question> pool, int amount) {
      final limit = math.min(amount, pool.length);
      for (var i = 0; i < limit && result.length < target; i++) {
        final item = pool[(i + offset) % pool.length];
        if (used.add(item.id)) result.add(item);
      }
    }

    takeFrom(
      unique.where((q) => priorityQuestionIds.contains(q.id)).toList(),
      blueprint.priorityQuestions,
    );
    takeFrom(
      poolFor((q) => q.difficulty >= 3),
      blueprint.hardQuestions,
    );
    takeFrom(
      poolFor((q) => q.difficulty == 2),
      blueprint.mediumQuestions,
    );
    takeFrom(
      poolFor((q) => q.difficulty < 2),
      blueprint.easyQuestions,
    );
    takeFrom(
      poolFor((_) => true),
      target - result.length,
    );

    return result.take(target).toList(growable: false);
  }

  static int scorePercent({
    required int correct,
    required int answered,
    required int total,
  }) {
    if (total <= 0) return 0;
    final safeAnswered = answered.clamp(0, total);
    final safeCorrect = correct.clamp(0, safeAnswered);
    return ((safeCorrect / total) * 100).round().clamp(0, 100);
  }

  static bool isConsistentResult({
    required int correct,
    required int answered,
    required int total,
  }) =>
      total >= 0 &&
      answered >= 0 &&
      correct >= 0 &&
      answered <= total &&
      correct <= answered;
}
