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
  final query = db.select(db.lessons)
    ..where((lesson) => lesson.subjectId.isIn(ids))
    ..orderBy([(t) => OrderingTerm(expression: t.createdAt)]);
  yield* query.watch();
});

final branchTasksProvider = StreamProvider<List<Task>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final subjects = await ref.watch(branchSubjectsProvider.future);
  final ids = subjects.map((s) => s.id).toSet();
  final query = db.select(db.tasks)
    ..where((task) => task.subjectId.isNull() | task.subjectId.isIn(ids))
    ..orderBy([
      (t) => OrderingTerm(
            expression: t.dueDate,
            mode: OrderingMode.asc,
          ),
    ]);
  yield* query.watch();
});

final branchQuestionsProvider = StreamProvider<List<Question>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final subjects = await ref.watch(branchSubjectsProvider.future);
  final ids = subjects.map((s) => s.id).toSet();
  final query = db.select(db.questions)
    ..where((q) => q.subjectId.isNull() | q.subjectId.isIn(ids))
    ..orderBy([(t) => OrderingTerm(expression: t.createdAt)]);
  yield* query.watch();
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
  final query = db.select(db.mistakes)
    ..where((m) => m.subjectId.isNull() | m.subjectId.isIn(ids))
    ..orderBy([(t) => OrderingTerm(expression: t.nextReviewAt)]);
  yield* query.watch();
});

final branchReviewsProvider = StreamProvider<List<Review>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final mistakes = await ref.watch(branchMistakesProvider.future);
  final cards = await ref.watch(branchFlashcardsProvider.future);
  final mistakeIds = mistakes.map((m) => m.id).toSet();
  final flashcardIds = cards.map((c) => c.id).toSet();
  final query = db.select(db.reviews)
    ..where(
      (review) =>
          (review.mistakeId.isNull() & review.flashcardId.isNull()) |
          review.mistakeId.isIn(mistakeIds) |
          review.flashcardId.isIn(flashcardIds),
    )
    ..orderBy([(t) => OrderingTerm.desc(t.scheduledAt)]);
  yield* query.watch();
});

final branchStudySessionsProvider = StreamProvider<List<StudySession>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final subjects = await ref.watch(branchSubjectsProvider.future);
  final ids = subjects.map((s) => s.id).toSet();
  final query = db.select(db.studySessions)
    ..where((session) => session.subjectId.isNull() | session.subjectId.isIn(ids))
    ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]);
  yield* query.watch();
});

final branchExamAttemptsProvider = StreamProvider<List<ExamAttempt>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final papers = await ref.watch(branchExamPapersProvider.future);
  final ids = papers.map((p) => p.id).toSet();
  final query = db.select(db.examAttempts)
    ..where((attempt) => attempt.paperId.isNull() | attempt.paperId.isIn(ids))
    ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]);
  yield* query.watch();
});


final branchDueMistakesProvider = StreamProvider<List<Mistake>>((ref) async* {
  final items = await ref.watch(branchMistakesProvider.future);
  yield items
      .where((m) => m.nextReviewAt == null || !m.nextReviewAt!.isAfter(DateTime.now()))
      .toList(growable: false);
});


final branchFlashcardsProvider = StreamProvider<List<Flashcard>>((ref) async* {
  final db = ref.watch(databaseProvider);
  final subjects = await ref.watch(branchSubjectsProvider.future);
  final ids = subjects.map((s) => s.id).toSet();
  final query = db.select(db.flashcards)
    ..where((card) => card.subjectId.isNull() | card.subjectId.isIn(ids))
    ..orderBy([(t) => OrderingTerm.desc(t.nextReviewAt)]);
  yield* query.watch();
});

final branchDueFlashcardsProvider = StreamProvider<List<Flashcard>>((ref) async* {
  final cards = await ref.watch(branchFlashcardsProvider.future);
  final now = DateTime.now();
  yield cards
      .where(
        (card) =>
            card.nextReviewAt == null || !card.nextReviewAt!.isAfter(now),
      )
      .toList(growable: false);
});

final branchTodayStudyMinutesProvider = Provider<int>((ref) {
  final sessions = ref.watch(branchStudySessionsProvider).value ?? const <StudySession>[];
  final now = DateTime.now();
  return sessions
      .where((s) => s.isFocusSession &&
          s.startedAt.year == now.year &&
          s.startedAt.month == now.month &&
          s.startedAt.day == now.day)
      .fold(0, (sum, s) => sum + s.durationMinutes);
});

final branchTotalStudyMinutesProvider = Provider<int>((ref) {
  final sessions = ref.watch(branchStudySessionsProvider).value ?? const <StudySession>[];
  return sessions.where((s) => s.isFocusSession).fold(0, (sum, s) => sum + s.durationMinutes);
});

final branchStudyStreakProvider = Provider<int>((ref) {
  final sessions = ref.watch(branchStudySessionsProvider).value ?? const <StudySession>[];
  final days = sessions
      .where((s) => s.isFocusSession && s.durationMinutes > 0)
      .map((s) => DateTime(s.startedAt.year, s.startedAt.month, s.startedAt.day))
      .toSet();
  var cursor = DateTime.now();
  cursor = DateTime(cursor.year, cursor.month, cursor.day);
  if (!days.contains(cursor)) {
    final yesterday = cursor.subtract(const Duration(days: 1));
    if (days.contains(yesterday)) cursor = yesterday;
  }
  var streak = 0;
  while (days.contains(cursor)) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return streak;
});

final branchLongestStudyStreakProvider = Provider<int>((ref) {
  final sessions = ref.watch(branchStudySessionsProvider).value ?? const <StudySession>[];
  final days = sessions
      .where((s) => s.isFocusSession && s.durationMinutes > 0)
      .map((s) => DateTime(s.startedAt.year, s.startedAt.month, s.startedAt.day))
      .toSet()
      .toList()
    ..sort();
  if (days.isEmpty) return 0;
  var longest = 1;
  var current = 1;
  for (var i = 1; i < days.length; i++) {
    if (days[i].difference(days[i - 1]).inDays == 1) {
      current++;
      if (current > longest) longest = current;
    } else {
      current = 1;
    }
  }
  return longest;
});


final branchDueFlashcardsCountProvider = Provider<int>((ref) {
  final cards = ref.watch(branchFlashcardsProvider).value ?? const <Flashcard>[];
  final now = DateTime.now();
  return cards.where((card) =>
      card.nextReviewAt == null || !card.nextReviewAt!.isAfter(now)).length;
});

final branchPendingTasksProvider = Provider<int>((ref) {
  final tasks = ref.watch(branchTasksProvider).value ?? const <Task>[];
  return tasks.where((task) => !task.completed).length;
});
