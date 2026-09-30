import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_provider.dart';
import 'branch_subject_filter.dart';
import 'foundation_question_bank_service.dart';
import 'student_branch_context.dart';

final branchSubjectsProvider = StreamProvider<List<Subject>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final branch = await ref.watch(studentBranchProvider.future);
  if (branch != null) {
    await const FoundationQuestionBankService().ensureForBranch(db, branch);
  }
  final stream = (db.select(db.subjects)
        ..orderBy([(t) => OrderingTerm(expression: t.name)]))
      .watch();
  yield* stream.map(
    (items) => branch == null
        ? items
        : items
            .where(
              (s) => BranchSubjectFilter.matches(
                branch: branch,
                subjectName: s.name,
              ),
            )
            .toList(growable: false),
  );
});

final branchLessonsProvider = StreamProvider<List<Lesson>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final subjects = await ref.watch(branchSubjectsProvider.future);
  final ids = subjects.map((s) => s.id).toSet();
  final stream = (db.select(db.lessons)
        ..orderBy([(t) => OrderingTerm(expression: t.createdAt)]))
      .watch();
  yield* stream.map(
    (items) => items
        .where((lesson) => ids.contains(lesson.subjectId))
        .toList(growable: false),
  );
});

final branchTasksProvider = StreamProvider<List<Task>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final subjects = await ref.watch(branchSubjectsProvider.future);
  final ids = subjects.map((s) => s.id).toSet();
  final stream = (db.select(db.tasks)
        ..orderBy([
          (t) => OrderingTerm(
                expression: t.dueDate,
                mode: OrderingMode.asc,
              ),
        ]))
      .watch();
  yield* stream.map(
    (items) => items
        .where((task) => task.subjectId == null || ids.contains(task.subjectId))
        .toList(growable: false),
  );
});

final branchQuestionsProvider = StreamProvider<List<Question>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final subjects = await ref.watch(branchSubjectsProvider.future);
  final ids = subjects.map((s) => s.id).toSet();
  final stream = (db.select(db.questions)
        ..orderBy([(t) => OrderingTerm(expression: t.createdAt)]))
      .watch();
  yield* stream.map(
    (items) => items
        .where((q) => q.subjectId == null || ids.contains(q.subjectId))
        .toList(growable: false),
  );
});

final branchExamPapersProvider = StreamProvider<List<ExamPaper>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final branch = await ref.watch(studentBranchProvider.future);
  final stream = (db.select(db.examPapers)
        ..orderBy([
          (t) => OrderingTerm.desc(t.year),
          (t) => OrderingTerm.asc(t.session),
        ]))
      .watch();

  yield* stream.map(
    (items) => branch == null
        ? items
        : items
            .where(
              (paper) =>
                  paper.branch == 'smart' ||
                  paper.branch == branch ||
                  (branch == BranchSubjectFilter.scientific &&
                      paper.branch == 'علمي') ||
                  (branch == BranchSubjectFilter.literary &&
                      paper.branch == 'أدبي'),
            )
            .toList(growable: false),
  );
});


final branchMistakesProvider = StreamProvider<List<Mistake>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final subjects = await ref.watch(branchSubjectsProvider.future);
  final ids = subjects.map((s) => s.id).toSet();
  final stream = (db.select(db.mistakes)
        ..orderBy([(t) => OrderingTerm(expression: t.nextReviewAt)]))
      .watch();
  yield* stream.map(
    (items) => items
        .where((m) => m.subjectId == null || ids.contains(m.subjectId))
        .toList(growable: false),
  );
});

final branchReviewsProvider = StreamProvider<List<Review>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final mistakes = await ref.watch(branchMistakesProvider.future);
  final ids = mistakes.map((m) => m.id).toSet();
  final stream = (db.select(db.reviews)
        ..orderBy([(t) => OrderingTerm.desc(t.scheduledAt)]))
      .watch();
  yield* stream.map(
    (items) => items
        .where((review) => review.mistakeId == null || ids.contains(review.mistakeId))
        .toList(growable: false),
  );
});

final branchStudySessionsProvider = StreamProvider<List<StudySession>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final subjects = await ref.watch(branchSubjectsProvider.future);
  final ids = subjects.map((s) => s.id).toSet();
  final stream = (db.select(db.studySessions)
        ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
      .watch();
  yield* stream.map(
    (items) => items
        .where((session) => session.subjectId == null || ids.contains(session.subjectId))
        .toList(growable: false),
  );
});

final branchExamAttemptsProvider = StreamProvider<List<ExamAttempt>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final papers = await ref.watch(branchExamPapersProvider.future);
  final ids = papers.map((p) => p.id).toSet();
  final stream = (db.select(db.examAttempts)
        ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
      .watch();
  yield* stream.map(
    (items) => items
        .where((attempt) => attempt.paperId == null || ids.contains(attempt.paperId))
        .toList(growable: false),
  );
});


final branchDueMistakesProvider = StreamProvider<List<Mistake>>((ref) async* {
  final items = await ref.watch(branchMistakesProvider.future);
  yield items
      .where((m) => m.nextReviewAt == null || !m.nextReviewAt!.isAfter(DateTime.now()))
      .toList(growable: false);
});
