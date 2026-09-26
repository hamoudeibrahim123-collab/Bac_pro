import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../../database/database_provider.dart';

final examPaperRepositoryProvider = Provider<ExamPaperRepository>((ref) {
  return ExamPaperRepository(ref.watch(databaseProvider));
});

final examPapersProvider = StreamProvider.autoDispose<List<ExamPaper>>((ref) {
  return ref.watch(examPaperRepositoryProvider).watchAll();
});

class ExamPaperRepository {
  ExamPaperRepository(this.db);
  final AppDatabase db;

  Stream<List<ExamPaper>> watchAll() =>
      (db.select(db.examPapers)..orderBy([
            (t) => OrderingTerm.desc(t.year),
            (t) => OrderingTerm.asc(t.session),
          ]))
          .watch();

  Stream<List<ExamPaper>> watchFiltered({
    int? year,
    String? branch,
    int? subjectId,
    String? session,
  }) {
    final query = db.select(db.examPapers);
    if (year != null) query.where((t) => t.year.equals(year));
    if (branch != null && branch.isNotEmpty)
      query.where((t) => t.branch.equals(branch));
    if (subjectId != null) query.where((t) => t.subjectId.equals(subjectId));
    if (session != null && session.isNotEmpty)
      query.where((t) => t.session.equals(session));
    query.orderBy([
      (t) => OrderingTerm.desc(t.year),
      (t) => OrderingTerm.asc(t.session),
    ]);
    return query.watch();
  }

  Future<int> add(ExamPapersCompanion paper) =>
      db.into(db.examPapers).insert(paper);
  Future<int> addQuestion(ExamQuestionsCompanion question) =>
      db.into(db.examQuestions).insert(question);

  Future<int> createPaperWithQuestions({
    required ExamPapersCompanion paper,
    required List<ExamQuestionsCompanion Function(int paperId)> questions,
  }) async {
    return db.transaction(() async {
      final paperId = await db.into(db.examPapers).insert(paper);
      for (final buildQuestion in questions) {
        await db.into(db.examQuestions).insert(buildQuestion(paperId));
      }
      return paperId;
    });
  }

  Future<({int paperId, int attemptId})> createPaperWithAttempt({
    required ExamPapersCompanion paper,
    required List<ExamQuestionsCompanion Function(int paperId)> questions,
    required String attemptTitle,
  }) async {
    if (questions.isEmpty) {
      throw ArgumentError.value(
        questions,
        'questions',
        'An exam paper with an active attempt must contain at least one question.',
      );
    }
    return db.transaction(() async {
      final paperId = await db.into(db.examPapers).insert(paper);
      for (final buildQuestion in questions) {
        await db.into(db.examQuestions).insert(buildQuestion(paperId));
      }
      final attemptId = await db
          .into(db.examAttempts)
          .insert(
            ExamAttemptsCompanion.insert(
              paperId: Value(paperId),
              title: attemptTitle,
              totalQuestions: questions.length,
              startedAt: DateTime.now(),
            ),
          );
      return (paperId: paperId, attemptId: attemptId);
    });
  }

  Future<List<ExamQuestion>> getQuestions(int paperId) {
    return (db.select(db.examQuestions)
          ..where((t) => t.paperId.equals(paperId))
          ..orderBy([(t) => OrderingTerm.asc(t.questionNumber)]))
        .get();
  }

  Stream<List<ExamQuestion>> watchQuestions(int paperId) =>
      (db.select(db.examQuestions)
            ..where((t) => t.paperId.equals(paperId))
            ..orderBy([(t) => OrderingTerm.asc(t.questionNumber)]))
          .watch();
}
