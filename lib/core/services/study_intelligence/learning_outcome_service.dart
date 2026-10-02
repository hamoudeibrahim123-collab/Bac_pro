import 'package:drift/drift.dart';

import '../../../database/app_database.dart';
import 'study_intelligence.dart';

class LearningOutcomeService {
  LearningOutcomeService(this.db);
  final AppDatabase db;

  Future<void> recordQuestionOutcome({
    required Question question,
    required bool correct,
    int responseTimeSeconds = 0,
  }) => db.transaction(
    () => recordQuestionOutcomeInTransaction(
      question: question,
      correct: correct,
      responseTimeSeconds: responseTimeSeconds,
    ),
  );

  Future<void> recordQuestionOutcomeInTransaction({
    required Question question,
    required bool correct,
    int responseTimeSeconds = 0,
  }) async {
    final now = DateTime.now();
    if (question.lessonId != null) {
      final lesson = await (db.select(
        db.lessons,
      )..where((t) => t.id.equals(question.lessonId!))).getSingleOrNull();
      if (lesson != null) {
        final update = AdaptiveMasteryEngine.update(
          currentMastery: lesson.mastery,
          correct: correct,
          difficulty: question.difficulty,
          responseTimeSeconds: responseTimeSeconds,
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
    final existing =
        await (db.select(db.mistakes)
              ..where((t) => t.questionId.equals(question.id))
              ..limit(1))
            .getSingleOrNull();
    if (!correct) {
      if (existing == null) {
        final update = AdaptiveMasteryEngine.update(
          currentMastery: 0,
          correct: false,
          difficulty: question.difficulty,
          responseTimeSeconds: responseTimeSeconds,
        );
        final mistakeId = await db
            .into(db.mistakes)
            .insert(
              MistakesCompanion.insert(
                questionId: Value(question.id),
                subjectId: Value(question.subjectId),
                lessonId: Value(question.lessonId),
                category: const Value('question'),
                note: Value('إجابة خاطئة: ' + question.question),
                mastery: Value(update.mastery),
                repetitions: const Value(0),
                nextReviewAt: Value(
                  now.add(Duration(days: update.nextReviewDays)),
                ),
              ),
            );
        await db
            .into(db.reviews)
            .insert(
              ReviewsCompanion.insert(
                mistakeId: Value(mistakeId),
                scheduledAt: now.add(Duration(days: update.nextReviewDays)),
                intervalDays: Value(update.nextReviewDays),
              ),
            );
      } else {
        await _updateMistake(
          existing,
          correct: false,
          difficulty: question.difficulty,
          now: now,
        );
      }
    } else if (existing != null) {
      await _updateMistake(
        existing,
        correct: true,
        difficulty: question.difficulty,
        now: now,
      );
    }
  }

  Future<void> _updateMistake(
    Mistake mistake, {
    required bool correct,
    required int difficulty,
    required DateTime now,
  }) async {
    final update = AdaptiveMasteryEngine.update(
      currentMastery: mistake.mastery,
      correct: correct,
      difficulty: difficulty,
    );
    final repetitions = correct ? mistake.repetitions + 1 : 0;
    final next = now.add(Duration(days: update.nextReviewDays));
    await (db.update(db.mistakes)..where((t) => t.id.equals(mistake.id))).write(
      MistakesCompanion(
        mastery: Value(update.mastery),
        repetitions: Value(repetitions),
        nextReviewAt: Value(next),
        updatedAt: Value(now),
      ),
    );
    await (db.update(db.reviews)..where(
          (t) => t.mistakeId.equals(mistake.id) & t.completedAt.isNull(),
        ))
        .write(ReviewsCompanion(completedAt: Value(now)));
    await db
        .into(db.reviews)
        .insert(
          ReviewsCompanion.insert(
            mistakeId: Value(mistake.id),
            scheduledAt: next,
            completedAt: Value(correct ? now : null),
            quality: Value(correct ? 4 : 1),
            intervalDays: Value(update.nextReviewDays),
          ),
        );
  }
}
