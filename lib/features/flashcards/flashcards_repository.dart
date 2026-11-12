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

  /// Records the recall outcome and its next schedule atomically.
  ///
  /// Returns false when the card was removed or the supplied snapshot is stale.
  /// This prevents a rapid double tap or a second review screen from inflating
  /// the repetition count or duplicating the review history.
  Future<bool> review(Flashcard card, int quality) async {
    if (quality < 0 || quality > 5) {
      throw ArgumentError.value(quality, 'quality', 'Quality must be 0..5.');
    }

    return db.transaction(() async {
      final current = await (db.select(db.flashcards)
            ..where((t) => t.id.equals(card.id)))
          .getSingleOrNull();
      if (current == null ||
          current.repetitions != card.repetitions ||
          current.lastReviewedAt != card.lastReviewedAt) {
        return false;
      }

      final now = DateTime.now();
      final reps = quality < 3 ? 0 : current.repetitions + 1;
      final next = ReviewEngine.nextReview(
        now: now,
        quality: quality,
        repetitions: reps,
      );
      final lastReviewedFilter = current.lastReviewedAt == null
          ? db.flashcards.lastReviewedAt.isNull()
          : db.flashcards.lastReviewedAt.equals(current.lastReviewedAt!);
      final updated = await (db.update(db.flashcards)
            ..where((t) =>
                t.id.equals(card.id) &
                t.repetitions.equals(current.repetitions) &
                lastReviewedFilter))
          .write(
        FlashcardsCompanion(
          repetitions: Value(reps),
          lastReviewedAt: Value(now),
          nextReviewAt: Value(next),
        ),
      );
      if (updated != 1) return false;

      await db.into(db.reviews).insert(
        ReviewsCompanion.insert(
          flashcardId: Value(card.id),
          scheduledAt: current.nextReviewAt ?? now,
          completedAt: Value(now),
          quality: Value(quality),
          intervalDays: Value(next.difference(now).inDays.clamp(1, 365)),
        ),
      );
      return true;
    });
  }
}
