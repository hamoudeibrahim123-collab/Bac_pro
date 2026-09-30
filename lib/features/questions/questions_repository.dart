import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/branch_scoped_repositories.dart';
import '../../database/app_database.dart';
import '../../database/database_provider.dart';

final questionsProvider = branchQuestionsProvider;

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
  }) =>
      db
          .into(db.questions)
          .insert(
            QuestionsCompanion.insert(
              subjectId: Value(subjectId),
              lessonId: Value(lessonId),
              question: question,
              answer: answer,
              explanation: Value(explanation),
              source: Value(source),
              optionsJson: Value(optionsJson),
              difficulty: Value(difficulty.clamp(1, 3)),
            ),
          );
}
