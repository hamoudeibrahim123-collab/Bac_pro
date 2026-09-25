import 'dart:math' as math;

import '../../database/app_database.dart';

class ExamSelectionResult {
  final List<Question> questions;
  const ExamSelectionResult(this.questions);
}

class ExamEngineService {
  const ExamEngineService();

  static int clampQuestionCount(int requested, int available) {
    if (available <= 0) return 0;
    return math.min(math.max(1, requested), available).toInt();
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
