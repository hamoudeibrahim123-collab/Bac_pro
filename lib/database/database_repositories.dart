import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_database.dart';
import '../core/services/study_intelligence/study_intelligence.dart';
import '../core/services/study_intelligence/adaptive_study_engine.dart';
import '../core/services/branch_scoped_repositories.dart';
import '../core/services/student_branch_context.dart';
import '../features/mistakes/mistakes_repository.dart';
import 'database_provider.dart';

final subjectsProvider = StreamProvider<List<Subject>>((ref) {
  final db = ref.watch(databaseProvider);

  return (db.select(
    db.subjects,
  )..orderBy([(t) => OrderingTerm(expression: t.name)])).watch();
});

final lessonsProvider = StreamProvider<List<Lesson>>((ref) {
  final db = ref.watch(databaseProvider);

  return (db.select(
    db.lessons,
  )..orderBy([(t) => OrderingTerm(expression: t.createdAt)])).watch();
});

final tasksProvider = StreamProvider<List<Task>>((ref) {
  final db = ref.watch(databaseProvider);

  return (db.select(db.tasks)..orderBy([
        (t) => OrderingTerm(expression: t.dueDate, mode: OrderingMode.asc),
      ]))
      .watch();
});

final examAttemptsProvider = StreamProvider<List<ExamAttempt>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(
    db.examAttempts,
  )..orderBy([(t) => OrderingTerm.desc(t.startedAt)])).watch();
});

final completedExamAccuracyProvider = Provider<double?>((ref) {
  final attempts =
      ref.watch(examAttemptsProvider).value ?? const <ExamAttempt>[];
  final completed = attempts.where((attempt) => attempt.finishedAt != null);
  final answered = completed.fold<int>(
    0,
    (sum, attempt) =>
        sum + attempt.answeredQuestions.clamp(0, attempt.totalQuestions),
  );
  final correct = completed.fold<int>(
    0,
    (sum, attempt) =>
        sum + attempt.correctQuestions.clamp(0, attempt.answeredQuestions),
  );
  if (answered == 0) return null;
  return (correct / answered).clamp(0, 1);
});

final examPapersDataProvider = StreamProvider<List<ExamPaper>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(
    db.examPapers,
  )..orderBy([(t) => OrderingTerm.desc(t.year)])).watch();
});

final reviewsProvider = StreamProvider<List<Review>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(
    db.reviews,
  )..orderBy([(t) => OrderingTerm.desc(t.scheduledAt)])).watch();
});

final studySessionsProvider = StreamProvider<List<StudySession>>((ref) {
  final db = ref.watch(databaseProvider);

  return (db.select(db.studySessions)..orderBy([
        (t) => OrderingTerm(expression: t.startedAt, mode: OrderingMode.desc),
      ]))
      .watch();
});

final subjectsCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);

  final query = db.selectOnly(db.subjects)
    ..addColumns([db.subjects.id.count()]);

  return query.watchSingle().map(
    (row) => row.read(db.subjects.id.count()) ?? 0,
  );
});

final lessonsCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);

  final query = db.selectOnly(db.lessons)..addColumns([db.lessons.id.count()]);

  return query.watchSingle().map((row) => row.read(db.lessons.id.count()) ?? 0);
});

final tasksCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);

  final query = db.selectOnly(db.tasks)..addColumns([db.tasks.id.count()]);

  return query.watchSingle().map((row) => row.read(db.tasks.id.count()) ?? 0);
});

final completedTasksCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);

  final query = db.selectOnly(db.tasks)
    ..addColumns([db.tasks.id.count()])
    ..where(db.tasks.completed.equals(true));

  return query.watchSingle().map((row) => row.read(db.tasks.id.count()) ?? 0);
});

final totalStudyMinutesProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);

  final query = db.selectOnly(db.studySessions)
    ..addColumns([db.studySessions.durationMinutes.sum()])
    ..where(db.studySessions.isFocusSession.equals(true));

  return query.watchSingle().map(
    (row) => row.read(db.studySessions.durationMinutes.sum()) ?? 0,
  );
});

final dueFlashcardsCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);
  final now = DateTime.now();
  final query = db.selectOnly(db.flashcards)
    ..addColumns([db.flashcards.id.count()])
    ..where(
      db.flashcards.nextReviewAt.isSmallerOrEqualValue(now) |
          db.flashcards.nextReviewAt.isNull(),
    );
  return query.watchSingle().map(
    (row) => row.read(db.flashcards.id.count()) ?? 0,
  );
});

final openMistakesCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);
  final query = db.selectOnly(db.mistakes)
    ..addColumns([db.mistakes.id.count()])
    ..where(db.mistakes.mastery.isSmallerThanValue(80));
  return query.watchSingle().map(
    (row) => row.read(db.mistakes.id.count()) ?? 0,
  );
});

final lessonByIdProvider = StreamProvider.family<Lesson?, int>((ref, lessonId) {
  final db = ref.watch(databaseProvider);
  return (db.select(
    db.lessons,
  )..where((t) => t.id.equals(lessonId))).watchSingleOrNull();
});

final lessonTasksProvider = StreamProvider.family<List<Task>, int>((
  ref,
  lessonId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.tasks)
        ..where((t) => t.lessonId.equals(lessonId))
        ..orderBy([
          (t) => OrderingTerm.asc(t.completed),
          (t) => OrderingTerm.asc(t.priority),
        ]))
      .watch();
});

final lessonFlashcardsProvider = StreamProvider.family<List<Flashcard>, int>((
  ref,
  lessonId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.flashcards)
        ..where((t) => t.lessonId.equals(lessonId))
        ..orderBy([(t) => OrderingTerm.desc(t.nextReviewAt)]))
      .watch();
});

final lessonQuestionsProvider = StreamProvider.family<List<Question>, int>((
  ref,
  lessonId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.questions)
        ..where((t) => t.lessonId.equals(lessonId))
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
      .watch();
});

final lessonNotesProvider = StreamProvider.family<List<Note>, int>((
  ref,
  lessonId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.notes)
        ..where((t) => t.lessonId.equals(lessonId))
        ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
      .watch();
});

final lessonFormulasProvider = StreamProvider.family<List<Formula>, int>((
  ref,
  lessonId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.formulas)
        ..where((t) => t.lessonId.equals(lessonId))
        ..orderBy([(t) => OrderingTerm.asc(t.name)]))
      .watch();
});

final lessonStudySessionsProvider =
    StreamProvider.family<List<StudySession>, int>((ref, lessonId) {
      final db = ref.watch(databaseProvider);
      return (db.select(db.studySessions)
            ..where((t) => t.lessonId.equals(lessonId))
            ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
          .watch();
    });

final subjectLessonsProvider = StreamProvider.family<List<Lesson>, int>((
  ref,
  subjectId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.lessons)
        ..where((t) => t.subjectId.equals(subjectId))
        ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
      .watch();
});

final subjectTasksProvider = StreamProvider.family<List<Task>, int>((
  ref,
  subjectId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.tasks)
        ..where((t) => t.subjectId.equals(subjectId))
        ..orderBy([
          (t) => OrderingTerm.asc(t.completed),
          (t) => OrderingTerm.asc(t.dueDate),
        ]))
      .watch();
});

final subjectFlashcardsProvider = StreamProvider.family<List<Flashcard>, int>((
  ref,
  subjectId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.flashcards)
        ..where((t) => t.subjectId.equals(subjectId))
        ..orderBy([(t) => OrderingTerm.desc(t.nextReviewAt)]))
      .watch();
});

final subjectQuestionsProvider = StreamProvider.family<List<Question>, int>((
  ref,
  subjectId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.questions)
        ..where((t) => t.subjectId.equals(subjectId))
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
      .watch();
});

final subjectMistakesProvider = StreamProvider.family<List<Mistake>, int>((
  ref,
  subjectId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.mistakes)
        ..where((t) => t.subjectId.equals(subjectId))
        ..orderBy([(t) => OrderingTerm.asc(t.nextReviewAt)]))
      .watch();
});

final subjectNotesProvider = StreamProvider.family<List<Note>, int>((
  ref,
  subjectId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.notes)
        ..where((t) => t.subjectId.equals(subjectId))
        ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
      .watch();
});

final subjectFormulasProvider = StreamProvider.family<List<Formula>, int>((
  ref,
  subjectId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.formulas)
        ..where((t) => t.subjectId.equals(subjectId))
        ..orderBy([(t) => OrderingTerm.asc(t.name)]))
      .watch();
});

final subjectStudySessionsProvider =
    StreamProvider.family<List<StudySession>, int>((ref, subjectId) {
      final db = ref.watch(databaseProvider);
      return (db.select(db.studySessions)
            ..where((t) => t.subjectId.equals(subjectId))
            ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
          .watch();
    });

final subjectExamPapersProvider = StreamProvider.family<List<ExamPaper>, int>((
  ref,
  subjectId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.examPapers)
        ..where((t) => t.subjectId.equals(subjectId))
        ..orderBy([
          (t) => OrderingTerm.desc(t.year),
          (t) => OrderingTerm.desc(t.createdAt),
        ]))
      .watch();
});

final subjectExamAttemptsProvider =
    StreamProvider.family<List<ExamAttempt>, int>((ref, subjectId) {
      final db = ref.watch(databaseProvider);
      final query =
          db.select(db.examAttempts).join([
              innerJoin(
                db.examPapers,
                db.examPapers.id.equalsExp(db.examAttempts.paperId),
              ),
            ])
            ..where(db.examPapers.subjectId.equals(subjectId))
            ..orderBy([OrderingTerm.desc(db.examAttempts.startedAt)]);
      return query.watch().map(
        (rows) => rows.map((row) => row.readTable(db.examAttempts)).toList(),
      );
    });

final subjectCurriculumDocumentsProvider =
    StreamProvider.family<List<CurriculumDocument>, int>((ref, subjectId) {
      final db = ref.watch(databaseProvider);
      return (db.select(db.curriculumDocuments)
            ..where((t) => t.subjectId.equals(subjectId))
            ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
          .watch();
    });

final lessonExamQuestionsProvider =
    StreamProvider.family<List<ExamQuestion>, int>((ref, lessonId) {
      final db = ref.watch(databaseProvider);
      return (db.select(db.examQuestions)
            ..where((t) => t.lessonId.equals(lessonId))
            ..orderBy([(t) => OrderingTerm.asc(t.questionNumber)]))
          .watch();
    });

final lessonMistakesProvider = StreamProvider.family<List<Mistake>, int>((
  ref,
  lessonId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.mistakes)
        ..where((t) => t.lessonId.equals(lessonId))
        ..orderBy([(t) => OrderingTerm.asc(t.nextReviewAt)]))
      .watch();
});

final subjectStudyMinutesProvider = StreamProvider.family<int, int>((
  ref,
  subjectId,
) {
  final db = ref.watch(databaseProvider);
  final total = db.studySessions.durationMinutes.sum();
  final now = DateTime.now();
  final query = db.selectOnly(db.studySessions)
    ..addColumns([total])
    ..where(
      db.studySessions.subjectId.equals(subjectId) &
          db.studySessions.isFocusSession.equals(true) &
          db.studySessions.startedAt.isSmallerOrEqualValue(now),
    );
  return query.watchSingle().map((row) => row.read(total) ?? 0);
});

final subjectAcademicYearMinutesProvider = StreamProvider.family<int, int>((
  ref,
  subjectId,
) {
  final db = ref.watch(databaseProvider);
  final now = DateTime.now();
  final academicYearStart = now.month >= 9
      ? DateTime(now.year, 9)
      : DateTime(now.year - 1, 9);
  final total = db.studySessions.durationMinutes.sum();
  final query = db.selectOnly(db.studySessions)
    ..addColumns([total])
    ..where(
      db.studySessions.subjectId.equals(subjectId) &
          db.studySessions.isFocusSession.equals(true) &
          db.studySessions.startedAt.isBiggerOrEqualValue(academicYearStart) &
          db.studySessions.startedAt.isSmallerOrEqualValue(now),
    );
  return query.watchSingle().map((row) => row.read(total) ?? 0);
});

final subjectMasteryProvider = StreamProvider.family<int, int>((
  ref,
  subjectId,
) {
  final db = ref.watch(databaseProvider);
  final lessons = db.lessons;
  final average = lessons.mastery.avg();
  final query = db.selectOnly(lessons)
    ..addColumns([average])
    ..where(lessons.subjectId.equals(subjectId));
  return query.watchSingle().map(
    (row) => (row.read(average) ?? 0).round().clamp(0, 100),
  );
});

final databaseActionsProvider = Provider<DatabaseActions>((ref) {
  return DatabaseActions(ref.watch(databaseProvider));
});

class DatabaseActions {
  final AppDatabase db;

  DatabaseActions(this.db);

  Future<int> addSubject({
    required String name,
    String colorHex = '#3157D5',
    String? icon,
    int coefficient = 1,
    int targetMastery = 80,
  }) {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError('اسم المادة مطلوب.');
    }
    final safeTargetMastery = targetMastery.clamp(0, 100);
    final safeCoefficient = coefficient.clamp(1, 100);
    return db
        .into(db.subjects)
        .insert(
          SubjectsCompanion.insert(
            name: normalizedName,
            colorHex: Value(
              colorHex.trim().isEmpty ? '#3157D5' : colorHex.trim(),
            ),
            icon: Value(icon),
            coefficient: Value(safeCoefficient),
            targetMastery: Value(safeTargetMastery),
          ),
        );
  }

  Future<int> addLesson({
    required int subjectId,
    required String title,
    String? description,
    int estimatedMinutes = 30,
  }) {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('عنوان الدرس مطلوب.');
    }
    final safeEstimatedMinutes = estimatedMinutes.clamp(1, 1440);
    return db
        .into(db.lessons)
        .insert(
          LessonsCompanion.insert(
            subjectId: subjectId,
            title: normalizedTitle,
            description: Value(description?.trim()),
            estimatedMinutes: Value(safeEstimatedMinutes),
          ),
        );
  }

  Future<int> addTask({
    required String title,
    String? description,
    int? subjectId,
    int? lessonId,
    DateTime? dueDate,
    int priority = 2,
    int estimatedMinutes = 30,
  }) {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('عنوان المهمة مطلوب.');
    }
    final safePriority = priority.clamp(1, 5);
    final safeEstimatedMinutes = estimatedMinutes.clamp(1, 1440);
    return db
        .into(db.tasks)
        .insert(
          TasksCompanion.insert(
            title: normalizedTitle,
            description: Value(description?.trim()),
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            dueDate: Value(dueDate),
            priority: Value(safePriority),
            estimatedMinutes: Value(safeEstimatedMinutes),
          ),
        );
  }

  Future<int> addStudySession({
    int? subjectId,
    int? lessonId,
    required DateTime startedAt,
    DateTime? endedAt,
    required int durationMinutes,
    bool isFocusSession = true,
    String sessionType = 'study',
  }) {
    final safeDurationMinutes = durationMinutes.clamp(0, 24 * 60);
    return db
        .into(db.studySessions)
        .insert(
          StudySessionsCompanion.insert(
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            startedAt: startedAt,
            endedAt: Value(endedAt),
            durationMinutes: safeDurationMinutes,
            isFocusSession: Value(isFocusSession),
            sessionType: Value(sessionType),
          ),
        );
  }

  Future<void> completeTask(int id) {
    return (db.update(db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        completed: const Value(true),
        completedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> addQuestion({
    required String question,
    required String answer,
    int? subjectId,
    int? lessonId,
    String? explanation,
    String? source,
    String? optionsJson,
    int difficulty = 2,
  }) {
    final normalizedQuestion = question.trim();
    final normalizedAnswer = answer.trim();
    if (normalizedQuestion.isEmpty || normalizedAnswer.isEmpty) {
      throw ArgumentError('نص السؤال والإجابة مطلوبان.');
    }
    final safeDifficulty = difficulty.clamp(1, 3);
    return db
        .into(db.questions)
        .insert(
          QuestionsCompanion.insert(
            question: normalizedQuestion,
            answer: normalizedAnswer,
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            explanation: Value(explanation),
            source: Value(source),
            optionsJson: Value(optionsJson),
            difficulty: Value(safeDifficulty),
          ),
        );
  }

  Future<int> addFlashcard({
    required String front,
    required String back,
    int? subjectId,
    int? lessonId,
    String tags = '',
    int difficulty = 2,
  }) {
    final normalizedFront = front.trim();
    final normalizedBack = back.trim();
    if (normalizedFront.isEmpty || normalizedBack.isEmpty) {
      throw ArgumentError('محتوى البطاقة مطلوب.');
    }
    final safeDifficulty = difficulty.clamp(1, 3);
    return db
        .into(db.flashcards)
        .insert(
          FlashcardsCompanion.insert(
            front: normalizedFront,
            back: normalizedBack,
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            tags: Value(tags.trim()),
            difficulty: Value(safeDifficulty),
            nextReviewAt: Value(DateTime.now()),
          ),
        );
  }

  Future<void> updateLesson({
    required int id,
    required String title,
    String? description,
    required int mastery,
    required int estimatedMinutes,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('عنوان الدرس مطلوب.');
    }
    await (db.update(db.lessons)..where((t) => t.id.equals(id))).write(
      LessonsCompanion(
        title: Value(normalizedTitle),
        description: Value(description?.trim()),
        mastery: Value(mastery.clamp(0, 100)),
        estimatedMinutes: Value(estimatedMinutes.clamp(1, 1440)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> addNote({
    required String title,
    required String content,
    int? subjectId,
    int? lessonId,
  }) {
    final normalizedTitle = title.trim();
    final normalizedContent = content.trim();
    if (normalizedTitle.isEmpty || normalizedContent.isEmpty) {
      throw ArgumentError('عنوان الملاحظة ومحتواها مطلوبان.');
    }
    return db
        .into(db.notes)
        .insert(
          NotesCompanion.insert(
            title: normalizedTitle,
            content: normalizedContent,
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
          ),
        );
  }

  Future<int> addFormula({
    required String name,
    required String expression,
    String? description,
    int? subjectId,
    int? lessonId,
  }) {
    final normalizedName = name.trim();
    final normalizedExpression = expression.trim();
    if (normalizedName.isEmpty || normalizedExpression.isEmpty) {
      throw ArgumentError('اسم القانون والتعبير مطلوبان.');
    }
    return db
        .into(db.formulas)
        .insert(
          FormulasCompanion.insert(
            name: normalizedName,
            expression: normalizedExpression,
            description: Value(description?.trim()),
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
          ),
        );
  }

  Future<void> deleteTask(int id) {
    return (db.delete(db.tasks)..where((t) => t.id.equals(id))).go();
  }
}

final studyStreakProvider = Provider<int>((ref) {
  final sessions =
      ref.watch(studySessionsProvider).value ?? const <StudySession>[];
  final days = sessions
      .where((s) => s.isFocusSession && s.durationMinutes > 0)
      .map(
        (s) => DateTime(s.startedAt.year, s.startedAt.month, s.startedAt.day),
      )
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

final longestStudyStreakProvider = Provider<int>((ref) {
  final sessions =
      ref.watch(studySessionsProvider).value ?? const <StudySession>[];
  final days =
      sessions
          .where((s) => s.isFocusSession && s.durationMinutes > 0)
          .map(
            (s) =>
                DateTime(s.startedAt.year, s.startedAt.month, s.startedAt.day),
          )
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

final todayStudyMinutesProvider = Provider<int>((ref) {
  final sessions =
      ref.watch(studySessionsProvider).value ?? const <StudySession>[];
  final now = DateTime.now();

  return sessions
      .where(
        (s) =>
            s.isFocusSession &&
            s.startedAt.year == now.year &&
            s.startedAt.month == now.month &&
            s.startedAt.day == now.day,
      )
      .fold(0, (sum, s) => sum + s.durationMinutes);
});

final pendingTasksProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);

  final query = db.selectOnly(db.tasks)
    ..addColumns([db.tasks.id.count()])
    ..where(db.tasks.completed.equals(false));

  return query.watchSingle().map((row) => row.read(db.tasks.id.count()) ?? 0);
});

final overdueTasksProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);
  final now = DateTime.now();

  final query = db.selectOnly(db.tasks)
    ..addColumns([db.tasks.id.count()])
    ..where(
      db.tasks.completed.equals(false) &
          db.tasks.dueDate.isSmallerThanValue(now),
    );

  return query.watchSingle().map((row) => row.read(db.tasks.id.count()) ?? 0);
});

final subjectSignalsProvider = Provider<List<SubjectSignal>>((ref) {
  final subjects = ref.watch(subjectsProvider).value ?? const <Subject>[];
  final lessons = ref.watch(lessonsProvider).value ?? const <Lesson>[];
  final sessions =
      ref.watch(studySessionsProvider).value ?? const <StudySession>[];
  final mistakes = ref.watch(mistakesProvider).value ?? const <Mistake>[];
  final reviews = ref.watch(reviewsProvider).value ?? const <Review>[];
  final now = DateTime.now();

  return subjects.map((subject) {
    final subjectLessons = lessons
        .where((l) => l.subjectId == subject.id)
        .toList();
    final mastery = subjectLessons.isEmpty
        ? 0
        : (subjectLessons.fold<int>(0, (sum, lesson) => sum + lesson.mastery) /
                  subjectLessons.length)
              .round()
              .clamp(0, 100);
    final minutes = sessions
        .where((s) => s.subjectId == subject.id && s.isFocusSession)
        .fold<int>(0, (sum, s) => sum + s.durationMinutes);
    final subjectMistakes = mistakes.where((m) => m.subjectId == subject.id);
    final recentCutoff = now.subtract(const Duration(days: 14));
    final dueReviews = reviews
        .where(
          (review) =>
              review.completedAt == null &&
              !review.scheduledAt.isAfter(now) &&
              review.mistakeId != null &&
              mistakes.any(
                (mistake) =>
                    mistake.id == review.mistakeId &&
                    mistake.subjectId == subject.id,
              ),
        )
        .length;

    return SubjectSignal(
      subjectId: subject.id,
      subjectName: subject.name,
      mastery: mastery,
      targetMastery: subject.targetMastery,
      studyMinutes: minutes,
      lessonCount: subjectLessons.length,
      recentErrors: subjectMistakes
          .where((m) => m.updatedAt.isAfter(recentCutoff))
          .length,
      dueReviews: dueReviews,
    );
  }).toList();
});

final diagnosticScoresProvider = FutureProvider<Map<int, int>>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  final branch = prefs.getString('onboarding_branch');
  if (branch == null) return const <int, int>{};
  final scores = <int, int>{};
  final prefix = 'subject_level_score_${branch}_';
  for (final key in prefs.getKeys().where((k) => k.startsWith(prefix))) {
    final id = int.tryParse(key.substring(prefix.length));
    final score = prefs.getInt(key);
    if (id != null && score != null) scores[id] = score.clamp(0, 100);
  }
  return scores;
});

final branchDiagnosticScoreProvider = FutureProvider<int?>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  final branch = prefs.getString('onboarding_branch');
  if (branch == null) return null;
  return prefs.getInt(branchScopedLevelScoreKey(branch))?.clamp(0, 100);
});

final smartRecommendationsProvider = Provider<List<StudyRecommendation>>((ref) {
  final subjects = ref.watch(branchSubjectsProvider).value ?? const <Subject>[];
  final lessons = ref.watch(branchLessonsProvider).value ?? const <Lesson>[];
  final mistakes = ref.watch(branchMistakesProvider).value ?? const <Mistake>[];
  final sessions =
      ref.watch(branchStudySessionsProvider).value ?? const <StudySession>[];
  final tasks = ref.watch(branchTasksProvider).value ?? const <Task>[];
  final reviews = ref.watch(branchReviewsProvider).value ?? const <Review>[];
  final exams =
      ref.watch(branchExamPapersProvider).value ?? const <ExamPaper>[];
  final examAttempts =
      ref.watch(branchExamAttemptsProvider).value ?? const <ExamAttempt>[];
  final diagnosticScores =
      ref.watch(diagnosticScoresProvider).value ?? const <int, int>{};
  final branchDiagnosticScore = ref.watch(branchDiagnosticScoreProvider).value;

  final adaptive = AdaptiveStudyEngine.build(
    subjects: subjects,
    lessons: lessons,
    mistakes: mistakes,
    sessions: sessions,
    tasks: tasks,
    reviews: reviews,
    exams: exams,
    examAttempts: examAttempts,
    diagnosticScores: diagnosticScores,
    branchDiagnosticScore: branchDiagnosticScore,
    availableMinutes: 60,
  );

  return adaptive
      .map(
        (item) => StudyRecommendation(
          subjectId: item.subjectId,
          title: item.title,
          reason: item.reason,
          recommendedMinutes: item.minutes,
          priority: item.priority,
          action: item.reason.contains('مراجعة')
              ? 'مراجعة متباعدة'
              : 'تعلم ثم تدريب',
        ),
      )
      .toList(growable: false);
});
