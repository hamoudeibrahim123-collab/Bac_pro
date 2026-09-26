import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/features/flashcards/flashcards_repository.dart';
import 'package:bac_pro/features/mistakes/mistakes_repository.dart';

void main() {
  test('wrong answer creates a due mistake and review, correct recovery advances it', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final questionId = await db
        .into(db.questions)
        .insert(
          QuestionsCompanion.insert(
            question: 'سؤال',
            answer: 'جواب',
            difficulty: const drift.Value(2),
          ),
        );
    final question = await (db.select(
      db.questions,
    )..where((q) => q.id.equals(questionId))).getSingle();

    final actions = MistakesActions(db);
    await actions.recordQuestionOutcome(question: question, correct: false);

    var mistakes = await db.select(db.mistakes).get();
    expect(mistakes, hasLength(1));
    expect(mistakes.single.mastery, 0);
    expect(mistakes.single.nextReviewAt, isNotNull);
    expect(await db.select(db.reviews).get(), hasLength(1));

    await actions.recordQuestionOutcome(question: question, correct: true);

    mistakes = await db.select(db.mistakes).get();
    expect(mistakes.single.repetitions, 1);
    expect(mistakes.single.nextReviewAt, isNotNull);
    expect(await db.select(db.reviews).get(), hasLength(2));
    expect(
      (await db.select(db.reviews).get()).where((r) => r.completedAt == null),
      isEmpty,
    );
  });

  test(
    'flashcard review persists quality, repetition and next review',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final id = await db
          .into(db.flashcards)
          .insert(
            FlashcardsCompanion.insert(
              front: 'سؤال',
              back: 'جواب',
              nextReviewAt: drift.Value(
                DateTime.now().subtract(const Duration(days: 1)),
              ),
            ),
          );
      final card = await (db.select(
        db.flashcards,
      )..where((f) => f.id.equals(id))).getSingle();

      await FlashcardsActions(db).review(card, 4);

      final updated = await (db.select(
        db.flashcards,
      )..where((f) => f.id.equals(id))).getSingle();
      expect(updated.repetitions, 1);
      expect(updated.lastReviewedAt, isNotNull);
      expect(updated.nextReviewAt, isNotNull);

      final reviews = await db.select(db.reviews).get();
      expect(reviews, hasLength(1));
      expect(reviews.single.quality, 4);
      expect(reviews.single.completedAt, isNotNull);
    },
  );
}
