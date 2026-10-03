import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_provider.dart';
import '../../core/services/study_intelligence/learning_outcome_service.dart';

final examAttemptRepositoryProvider = Provider<ExamAttemptRepository>(
  (ref) => ExamAttemptRepository(ref.watch(databaseProvider)),
);

class ExamAttemptRepository {
  ExamAttemptRepository(this.db);
  final AppDatabase db;

  Future<int> start({
    int? paperId,
    required String title,
    required int totalQuestions,
  }) async {
    if (totalQuestions <= 0) {
      throw ArgumentError.value(
        totalQuestions,
        'totalQuestions',
        'An exam attempt must contain at least one question.',
      );
    }
    return db.transaction(() async {
      final query = db.select(db.examAttempts)
        ..where(
          (t) =>
              t.finishedAt.isNull() &
              (paperId == null
                  ? t.paperId.isNull()
                  : t.paperId.equals(paperId)),
        )
        ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
        ..limit(1);
      final existing = await query.getSingleOrNull();
      if (existing != null) return existing.id;

      return db
          .into(db.examAttempts)
          .insert(
            ExamAttemptsCompanion.insert(
              paperId: Value(paperId),
              title: title,
              totalQuestions: totalQuestions,
              startedAt: DateTime.now(),
            ),
          );
    });
  }

  Future<int> finish(int id, {required int durationSeconds}) async {
    return db.transaction(() async {
      final existing = await (db.select(
        db.examAttempts,
      )..where((t) => t.id.equals(id))).getSingleOrNull();

      if (existing == null || existing.finishedAt != null) return 0;

      final answers = await (db.select(
        db.examAttemptAnswers,
      )..where((t) => t.attemptId.equals(id))).get();
      final answered = answers.length.clamp(0, existing.totalQuestions);
      final correct = answers
          .where((answer) => answer.correct)
          .length
          .clamp(0, answered);

      final finishedAt = DateTime.now();
      final actualDuration = finishedAt
          .difference(existing.startedAt)
          .inSeconds
          .clamp(0, 86400);
      return (db.update(
        db.examAttempts,
      )..where((t) => t.id.equals(id) & t.finishedAt.isNull())).write(
        ExamAttemptsCompanion(
          finishedAt: Value(finishedAt),
          answeredQuestions: Value(answered),
          correctQuestions: Value(correct),
          durationSeconds: Value(
            actualDuration.clamp(0, durationSeconds.clamp(0, 86400)),
          ),
        ),
      );
    });
  }

  Future<bool> addAnswer({
    required int attemptId,
    required int questionId,
    required bool correct,
  }) async {
    return db.transaction(() async {
      final attempt = await (db.select(
        db.examAttempts,
      )..where((t) => t.id.equals(attemptId))).getSingleOrNull();
      if (attempt == null || attempt.finishedAt != null) return false;

      final question = await (db.select(
        db.examQuestions,
      )..where((t) => t.id.equals(questionId))).getSingleOrNull();
      if (question == null ||
          (attempt.paperId != null && question.paperId != attempt.paperId)) {
        return false;
      }

      final existing =
          await (db.select(db.examAttemptAnswers)..where(
                (t) =>
                    t.attemptId.equals(attemptId) &
                    t.questionId.equals(questionId),
              ))
              .getSingleOrNull();

      if (existing != null) {
        return false;
      }

      await db
          .into(db.examAttemptAnswers)
          .insert(
            ExamAttemptAnswersCompanion.insert(
              attemptId: attemptId,
              questionId: questionId,
              correct: correct,
            ),
          );
      return true;
    });
  }

  Future<bool> addAnswerWithOutcome({
    required int attemptId,
    required int examQuestionId,
    required Question sourceQuestion,
    required bool correct,
  }) async {
    return db.transaction(() async {
      final attempt = await (db.select(
        db.examAttempts,
      )..where((t) => t.id.equals(attemptId))).getSingleOrNull();
      if (attempt == null || attempt.finishedAt != null) return false;

      final examQuestion = await (db.select(
        db.examQuestions,
      )..where((t) => t.id.equals(examQuestionId))).getSingleOrNull();
      if (examQuestion == null ||
          (attempt.paperId != null &&
              examQuestion.paperId != attempt.paperId) ||
          examQuestion.sourceQuestionId != sourceQuestion.id) {
        return false;
      }

      final existing =
          await (db.select(db.examAttemptAnswers)..where(
                (t) =>
                    t.attemptId.equals(attemptId) &
                    t.questionId.equals(examQuestionId),
              ))
              .getSingleOrNull();
      if (existing != null) return false;

      await db
          .into(db.examAttemptAnswers)
          .insert(
            ExamAttemptAnswersCompanion.insert(
              attemptId: attemptId,
              questionId: examQuestionId,
              correct: correct,
            ),
          );

      await LearningOutcomeService(db).recordQuestionOutcomeInTransaction(
        question: sourceQuestion,
        correct: correct,
      );
      return true;
    });
  }

  Future<ExamAttempt?> findActive({int? paperId}) async {
    final query = db.select(db.examAttempts)
      ..where((t) => t.finishedAt.isNull());
    if (paperId != null) {
      query.where((t) => t.paperId.equals(paperId));
    }
    query
      ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
      ..limit(1);
    return query.getSingleOrNull();
  }

  Future<ExamAttempt?> findActiveSmart() async {
    final query =
        db.select(db.examAttempts).join([
            innerJoin(
              db.examPapers,
              db.examPapers.id.equalsExp(db.examAttempts.paperId),
            ),
          ])
          ..where(
            db.examAttempts.finishedAt.isNull() &
                db.examPapers.examType.equals('smart'),
          )
          ..orderBy([OrderingTerm.desc(db.examAttempts.startedAt)])
          ..limit(1);
    final row = await query.getSingleOrNull();
    return row?.readTable(db.examAttempts);
  }

  Stream<List<ExamAttempt>> watchAll() => (db.select(
    db.examAttempts,
  )..orderBy([(t) => OrderingTerm.desc(t.startedAt)])).watch();

  Stream<List<ExamAttemptAnswer>> watchAnswers(int attemptId) => (db.select(
    db.examAttemptAnswers,
  )..where((t) => t.attemptId.equals(attemptId))).watch();
}
