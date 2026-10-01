import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_provider.dart';
import '../reviews/review_engine.dart';

final flashcardsProvider = StreamProvider<List<Flashcard>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(
    db.flashcards,
  )..orderBy([(t) => OrderingTerm(expression: t.nextReviewAt)])).watch();
});

final dueFlashcardsProvider = StreamProvider<List<Flashcard>>((ref) {
  final db = ref.watch(databaseProvider);
  final now = DateTime.now();
  return (db.select(db.flashcards)
        ..where(
          (t) =>
              t.nextReviewAt.isSmallerOrEqualValue(now) |
              t.nextReviewAt.isNull(),
        )
        ..orderBy([(t) => OrderingTerm(expression: t.nextReviewAt)]))
      .watch();
});

final flashcardsActionsProvider = Provider<FlashcardsActions>(
  (ref) => FlashcardsActions(ref.watch(databaseProvider)),
);

class FlashcardsActions {
  final AppDatabase db;
  FlashcardsActions(this.db);

  Future<int> add({
    int? subjectId,
    int? lessonId,
    required String front,
    required String back,
    String tags = '',
    int difficulty = 2,
  }) {
    final normalizedFront = front.trim();
    final normalizedBack = back.trim();
    if (normalizedFront.isEmpty || normalizedBack.isEmpty) {
      throw ArgumentError('وجه البطاقة وإجابتها مطلوبان.');
    }
    final safeDifficulty = difficulty.clamp(1, 3);
    return db
      .into(db.flashcards)
      .insert(
        FlashcardsCompanion.insert(
          subjectId: Value(subjectId),
          lessonId: Value(lessonId),
          front: normalizedFront,
          back: normalizedBack,
          tags: Value(tags.trim()),
          difficulty: Value(safeDifficulty),
        ),
      );
  }

  Future<void> review(Flashcard card, int quality) async {
    final now = DateTime.now();
    final reps = quality < 3 ? 0 : card.repetitions + 1;
    final next = ReviewEngine.nextReview(
      now: now,
      quality: quality,
      repetitions: reps,
    );
    await (db.update(db.flashcards)..where((t) => t.id.equals(card.id))).write(
      FlashcardsCompanion(
        repetitions: Value(reps),
        lastReviewedAt: Value(now),
        nextReviewAt: Value(next),
      ),
    );
    await db
        .into(db.reviews)
        .insert(
          ReviewsCompanion.insert(
            flashcardId: Value(card.id),
            scheduledAt: card.nextReviewAt ?? now,
            completedAt: Value(now),
            quality: Value(quality),
            intervalDays: Value(next.difference(now).inDays.clamp(1, 365)),
          ),
        );
  }
}
