import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_provider.dart';

final questionsProvider = StreamProvider<List<Question>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.questions)..orderBy([
        (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
      ]))
      .watch();
});

final questionsActionsProvider = Provider<QuestionsActions>(
  (ref) => QuestionsActions(ref.watch(databaseProvider)),
);

class QuestionsActions {
  final AppDatabase db;
  QuestionsActions(this.db);

  Future<int> add({
    int? subjectId,
    int? lessonId,
    required String question,
    required String answer,
    String? explanation,
    String? source,
    String? optionsJson,
    int difficulty = 2,
  }) => db
      .into(db.questions)
      .insert(
        QuestionsCompanion.insert(
          subjectId: Value(subjectId),
          lessonId: Value(lessonId),
          question: question.trim(),
          answer: answer.trim(),
          explanation: Value(explanation?.trim()),
          source: Value(source?.trim()),
          optionsJson: Value(optionsJson),
          difficulty: Value(difficulty.clamp(1, 3)),
        ),
      );

  Future<void> update({
    required int id,
    required String question,
    required String answer,
    String? explanation,
    String? source,
    String? optionsJson,
    int? subjectId,
    int? lessonId,
    required int difficulty,
  }) async {
    await (db.update(db.questions)..where((t) => t.id.equals(id))).write(
      QuestionsCompanion(
        question: Value(question.trim()),
        answer: Value(answer.trim()),
        explanation: Value(explanation?.trim()),
        source: Value(source?.trim()),
        optionsJson: Value(optionsJson),
        subjectId: Value(subjectId),
        lessonId: Value(lessonId),
        difficulty: Value(difficulty.clamp(1, 3)),
      ),
    );
  }

  Future<void> delete(int id) async {
    await db.transaction(() async {
      final mistakes = await (db.select(
        db.mistakes,
      )..where((t) => t.questionId.equals(id))).get();
      for (final mistake in mistakes) {
        await (db.delete(
          db.reviews,
        )..where((t) => t.mistakeId.equals(mistake.id))).go();
        await (db.delete(
          db.mistakes,
        )..where((t) => t.id.equals(mistake.id))).go();
      }
      await (db.update(db.examQuestions)
            ..where((t) => t.sourceQuestionId.equals(id)))
          .write(const ExamQuestionsCompanion(sourceQuestionId: Value(null)));
      await (db.delete(db.questions)..where((t) => t.id.equals(id))).go();
    });
  }
}
