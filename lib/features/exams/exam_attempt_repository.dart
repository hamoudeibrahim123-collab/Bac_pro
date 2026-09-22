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
  Future<int> finish(int id, {required int answered, required int correct, required int durationSeconds}) =>
      (db.update(db.examAttempts)..where((t) => t.id.equals(id))).write(ExamAttemptsCompanion(
        finishedAt: Value(DateTime.now()), answeredQuestions: Value(answered), correctQuestions: Value(correct), durationSeconds: Value(durationSeconds),
      ));
  Future<void> addAnswer({required int attemptId, required int questionId, required bool correct}) =>
      db.into(db.examAttemptAnswers).insert(ExamAttemptAnswersCompanion.insert(attemptId: attemptId, questionId: questionId, correct: correct));
  Stream<List<ExamAttempt>> watchAll() => (db.select(db.examAttempts)..orderBy([(t) => OrderingTerm.desc(t.startedAt)])).watch();
  Stream<List<ExamAttemptAnswer>> watchAnswers(int attemptId) =>
      (db.select(db.examAttemptAnswers)..where((t) => t.attemptId.equals(attemptId))).watch();
}
