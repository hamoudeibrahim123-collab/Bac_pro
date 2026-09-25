import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../database/app_database.dart';
import '../../database/database_provider.dart';

final examAttemptRepositoryProvider = Provider<ExamAttemptRepository>((ref) => ExamAttemptRepository(ref.watch(databaseProvider)));

class ExamAttemptRepository {
  ExamAttemptRepository(this.db);
  final AppDatabase db;
  Future<int> start({int? paperId, required String title, required int totalQuestions}) =>
      db.into(db.examAttempts).insert(ExamAttemptsCompanion.insert(paperId: Value(paperId), title: title, totalQuestions: totalQuestions, startedAt: DateTime.now()));
  Future<int> finish(int id, {required int answered, required int correct, required int durationSeconds}) async {
    final existing = await (db.select(db.examAttempts)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (existing == null || existing.finishedAt != null) return 0;
    return (db.update(db.examAttempts)..where((t) => t.id.equals(id) & t.finishedAt.isNull())).write(
      ExamAttemptsCompanion(
        finishedAt: Value(DateTime.now()),
        answeredQuestions: Value(answered.clamp(0, existing.totalQuestions)),
        correctQuestions: Value(correct.clamp(0, answered.clamp(0, existing.totalQuestions))),
        durationSeconds: Value(durationSeconds.clamp(0, 86400)),
      ),
    );
  }
  Future<void> addAnswer({required int attemptId, required int questionId, required bool correct}) async {
    final existing = await (db.select(db.examAttemptAnswers)
      ..where((t) => t.attemptId.equals(attemptId) & t.questionId.equals(questionId)))
      .getSingleOrNull();
    if (existing != null) {
      await (db.update(db.examAttemptAnswers)..where((t) => t.id.equals(existing.id)))
          .write(ExamAttemptAnswersCompanion(correct: Value(correct), answeredAt: Value(DateTime.now())));
      return;
    }
    await db.into(db.examAttemptAnswers).insert(
      ExamAttemptAnswersCompanion.insert(attemptId: attemptId, questionId: questionId, correct: correct),
    );
  }
  Stream<List<ExamAttempt>> watchAll() => (db.select(db.examAttempts)..orderBy([(t) => OrderingTerm.desc(t.startedAt)])).watch();
  Stream<List<ExamAttemptAnswer>> watchAnswers(int attemptId) =>
      (db.select(db.examAttemptAnswers)..where((t) => t.attemptId.equals(attemptId))).watch();
}
