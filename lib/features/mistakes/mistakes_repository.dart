import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_provider.dart';
import '../reviews/review_engine.dart';

final mistakesProvider = StreamProvider<List<Mistake>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(
    db.mistakes,
  )..orderBy([(t) => OrderingTerm(expression: t.nextReviewAt)])).watch();
});

final dueMistakesProvider = StreamProvider<List<Mistake>>((ref) {
  final db = ref.watch(databaseProvider);
  final now = DateTime.now();
  return (db.select(db.mistakes)
        ..where(
          (t) =>
              t.nextReviewAt.isSmallerOrEqualValue(now) |
              t.nextReviewAt.isNull(),
        )
        ..orderBy([(t) => OrderingTerm(expression: t.nextReviewAt)]))
      .watch();
});

final mistakesActionsProvider = Provider<MistakesActions>(
  (ref) => MistakesActions(ref.watch(databaseProvider)),
);

class MistakesActions {
  final AppDatabase db;
  MistakesActions(this.db);

  Future<int> add({
    int? questionId,
    int? subjectId,
    int? lessonId,
    String category = 'understanding',
    String? note,
  }) => db
      .into(db.mistakes)
      .insert(
        MistakesCompanion.insert(
          questionId: Value(questionId),
          subjectId: Value(subjectId),
          lessonId: Value(lessonId),
          category: Value(category),
          note: Value(note),
        ),
      );

  Future<void> resolve(Mistake mistake, {required bool understood}) async {
    final now = DateTime.now();
    final mastery = (mistake.mastery + (understood ? 25 : -10)).clamp(0, 100);
    final reps = understood ? mistake.repetitions + 1 : 0;
    final next = ReviewEngine.nextReview(
      now: now,
      quality: understood ? 4 : 1,
      repetitions: reps,
    );
    await (db.update(db.mistakes)..where((t) => t.id.equals(mistake.id))).write(
      MistakesCompanion(
        mastery: Value(mastery),
        repetitions: Value(reps),
        nextReviewAt: Value(next),
        updatedAt: Value(now),
      ),
    );
  }
}
