import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_provider.dart';
import '../reviews/review_engine.dart';
import '../../core/services/study_intelligence/study_intelligence.dart';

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
    if (front.trim().isEmpty || back.trim().isEmpty) {
      throw ArgumentError('السؤال والجواب مطلوبان.');
    }
    return db
        .into(db.flashcards)
        .insert(
          FlashcardsCompanion.insert(
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            front: front.trim(),
            back: back.trim(),
            tags: Value(tags.trim()),
            difficulty: Value(difficulty.clamp(1, 3)),
          ),
        );
  }

  Future<void> update({
    required int id,
    int? subjectId,
    int? lessonId,
    required String front,
    required String back,
    String tags = '',
    required int difficulty,
  }) async {
    if (front.trim().isEmpty || back.trim().isEmpty) {
      throw ArgumentError('السؤال والجواب مطلوبان.');
    }
    final changed =
        await (db.update(db.flashcards)..where((t) => t.id.equals(id))).write(
          FlashcardsCompanion(
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            front: Value(front.trim()),
            back: Value(back.trim()),
            tags: Value(tags.trim()),
            difficulty: Value(difficulty.clamp(1, 3)),
          ),
        );
    if (changed == 0) throw StateError('البطاقة غير موجودة.');
  }

  Future<void> delete(int id) async {
    await db.transaction(() async {
      await (db.delete(
        db.reviews,
      )..where((t) => t.flashcardId.equals(id))).go();
      await (db.delete(db.flashcards)..where((t) => t.id.equals(id))).go();
    });
  }

  Future<void> review(Flashcard card, int quality) async {
    final now = DateTime.now();
    final reps = quality < 3 ? 0 : card.repetitions + 1;
    final next = ReviewEngine.nextReview(
      now: now,
      quality: quality,
      repetitions: reps,
    );

    await db.transaction(() async {
      await (db.update(
        db.flashcards,
      )..where((t) => t.id.equals(card.id))).write(
        FlashcardsCompanion(
          repetitions: Value(reps),
          lastReviewedAt: Value(now),
          nextReviewAt: Value(next),
        ),
      );

      if (card.lessonId != null) {
        final lesson = await (db.select(
          db.lessons,
        )..where((t) => t.id.equals(card.lessonId!))).getSingleOrNull();
        if (lesson != null) {
          final update = AdaptiveMasteryEngine.update(
            currentMastery: lesson.mastery,
            correct: quality >= 3,
            difficulty: card.difficulty,
          );
          await (db.update(
            db.lessons,
          )..where((t) => t.id.equals(lesson.id))).write(
            LessonsCompanion(
              mastery: Value(update.mastery),
              updatedAt: Value(now),
            ),
          );
        }
      }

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
    });
  }
}
