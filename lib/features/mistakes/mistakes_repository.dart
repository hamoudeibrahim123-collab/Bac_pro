import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/study_intelligence/study_intelligence.dart';
import '../../database/app_database.dart';
import '../../database/database_provider.dart';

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
  }) {
    final normalizedCategory = category.trim();
    final normalizedNote = note?.trim();
    if (normalizedCategory.isEmpty) {
      throw ArgumentError('تصنيف الخطأ مطلوب.');
    }
    return db.into(db.mistakes).insert(
      MistakesCompanion.insert(
        questionId: Value(questionId),
        subjectId: Value(subjectId),
        lessonId: Value(lessonId),
        category: Value(normalizedCategory),
        note: Value(
          normalizedNote == null || normalizedNote.isEmpty
              ? null
              : normalizedNote,
        ),
      ),
    );
  }

  Future<void> resolve(Mistake mistake, {required bool understood}) async {
    final now = DateTime.now();
    final update = AdaptiveMasteryEngine.update(
      currentMastery: mistake.mastery,
      correct: understood,
      difficulty: 3,
    );
    final reps = understood ? mistake.repetitions + 1 : 0;
    final next = now.add(Duration(days: update.nextReviewDays));
    await db.transaction(() async {
      await (db.update(db.mistakes)..where((t) => t.id.equals(mistake.id))).write(
        MistakesCompanion(
          mastery: Value(update.mastery),
          repetitions: Value(reps),
          nextReviewAt: Value(next),
          updatedAt: Value(now),
        ),
      );
      await (db.update(db.reviews)
            ..where(
              (t) =>
                  t.mistakeId.equals(mistake.id) &
                  t.completedAt.isNull(),
            ))
          .write(ReviewsCompanion(completedAt: Value(now)));
      await db.into(db.reviews).insert(
        ReviewsCompanion.insert(
          mistakeId: Value(mistake.id),
          scheduledAt: next,
          completedAt: Value(understood ? now : null),
          quality: Value(understood ? 4 : 1),
          intervalDays: Value(update.nextReviewDays),
        ),
      );
    });
  }

  Future<void> recordExamQuestionOutcome({
    required ExamQuestion question,
    required int paperId,
    int? subjectId,
    required bool correct,
  }) async {
    final now = DateTime.now();
    final key = 'exam:$paperId:${question.questionNumber}';
    await db.transaction(() async {
      final existing = await (db.select(db.mistakes)
            ..where(
              (t) =>
                  t.category.equals('exam_question') &
                  t.note.equals(key),
            )
            ..limit(1))
          .getSingleOrNull();

      if (correct) {
        if (existing != null) {
          await _updateMistake(
            existing,
            correct: true,
            difficulty: question.difficulty,
            now: now,
          );
        }
        return;
      }

      if (existing == null) {
        final update = AdaptiveMasteryEngine.update(
          currentMastery: 0,
          correct: false,
          difficulty: question.difficulty,
        );
        final mistakeId = await db.into(db.mistakes).insert(
              MistakesCompanion.insert(
                subjectId: Value(subjectId),
                lessonId: Value(question.lessonId),
                category: const Value('exam_question'),
                note: Value(key),
                mastery: Value(update.mastery),
                repetitions: const Value(0),
                nextReviewAt:
                    Value(now.add(Duration(days: update.nextReviewDays))),
              ),
            );
        await db.into(db.reviews).insert(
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
    });
  }

  Future<void> recordQuestionOutcome({
    required Question question,
    required bool correct,
    int responseTimeSeconds = 0,
    String source = 'practice',
    String? responseText,
    String? conceptTag,
    int hintsUsed = 0,
    int? confidence,
    String? errorCategory,
    DateTime? occurredAt,
  }) async {
    if (responseTimeSeconds < 0) {
      throw ArgumentError.value(responseTimeSeconds, 'responseTimeSeconds');
    }
    if (hintsUsed < 0) throw ArgumentError.value(hintsUsed, 'hintsUsed');
    if (confidence != null && (confidence < 1 || confidence > 5)) {
      throw ArgumentError.value(confidence, 'confidence');
    }
    const sources = {'practice', 'diagnostic', 'smart_exam', 'tutor'};
    if (!sources.contains(source)) {
      throw ArgumentError.value(source, 'source');
    }
    final normalizedConcept = conceptTag?.trim();
    final normalizedResponse = responseText?.trim();
    final normalizedError = errorCategory?.trim();
    final now = occurredAt ?? DateTime.now();

    await db.transaction(() async {
      await db.customStatement(
        'INSERT INTO practice_attempts '
        '(question_id, subject_id, lesson_id, concept_tag, source, '
        'response_text, is_correct, response_time_seconds, difficulty, '
        'hints_used, confidence, error_category, occurred_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          Variable.withInt(question.id),
          Variable<int>(question.subjectId, DriftSqlType.int),
          Variable<int>(question.lessonId, DriftSqlType.int),
          Variable<String>(
            normalizedConcept == null || normalizedConcept.isEmpty
                ? null
                : normalizedConcept,
            DriftSqlType.string,
          ),
          Variable.withString(source),
          Variable<String>(
            normalizedResponse == null || normalizedResponse.isEmpty
                ? null
                : normalizedResponse,
            DriftSqlType.string,
          ),
          Variable.withInt(correct ? 1 : 0),
          Variable.withInt(responseTimeSeconds.clamp(0, 86400)),
          Variable.withInt(question.difficulty.clamp(1, 3)),
          Variable.withInt(hintsUsed),
          Variable<int>(confidence, DriftSqlType.int),
          Variable<String>(
            normalizedError == null || normalizedError.isEmpty
                ? null
                : normalizedError,
            DriftSqlType.string,
          ),
          Variable.withString(now.toIso8601String()),
        ],
      );
      if (question.lessonId != null) {
        final lesson = await (db.select(db.lessons)
              ..where((t) => t.id.equals(question.lessonId!)))
            .getSingleOrNull();
        if (lesson != null) {
          final update = AdaptiveMasteryEngine.update(
            currentMastery: lesson.mastery,
            correct: correct,
            difficulty: question.difficulty,
            responseTimeSeconds: responseTimeSeconds,
          );
          await (db.update(db.lessons)..where((t) => t.id.equals(lesson.id))).write(
            LessonsCompanion(
              mastery: Value(update.mastery),
              updatedAt: Value(now),
            ),
          );
        }
      }

      final existing = await (db.select(db.mistakes)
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
          final mistakeId = await db.into(db.mistakes).insert(
                MistakesCompanion.insert(
                  questionId: Value(question.id),
                  subjectId: Value(question.subjectId),
                  lessonId: Value(question.lessonId),
                  category: const Value('question'),
                  note: Value('إجابة خاطئة: ${question.question}'),
                  mastery: Value(update.mastery),
                  repetitions: const Value(0),
                  nextReviewAt: Value(now.add(Duration(days: update.nextReviewDays))),
                ),
              );
          await db.into(db.reviews).insert(
                ReviewsCompanion.insert(
                  mistakeId: Value(mistakeId),
                  scheduledAt: now.add(Duration(days: update.nextReviewDays)),
                  intervalDays: Value(update.nextReviewDays),
                ),
              );
        } else {
          await _updateMistake(existing, correct: false, difficulty: question.difficulty, now: now);
        }
      } else if (existing != null) {
        await _updateMistake(existing, correct: true, difficulty: question.difficulty, now: now);
      }
    });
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
    await (db.update(db.reviews)
          ..where(
            (t) =>
                t.mistakeId.equals(mistake.id) &
                t.completedAt.isNull(),
          ))
        .write(ReviewsCompanion(completedAt: Value(now)));
    await db.into(db.reviews).insert(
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
