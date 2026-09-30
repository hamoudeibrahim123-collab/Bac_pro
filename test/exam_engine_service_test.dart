import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:bac_pro/features/exams/exam_attempt_repository.dart';
import 'package:bac_pro/features/exams/exam_paper_repository.dart';
import 'package:bac_pro/features/exams/exam_engine_service.dart';
import 'package:bac_pro/database/app_database.dart';

void main() {

  test('reuses an existing active official attempt', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = ExamAttemptRepository(db);

    final first = await repo.start(
      title: 'محاولة',
      totalQuestions: 3,
    );
    final second = await repo.start(
      title: 'محاولة ثانية',
      totalQuestions: 3,
    );

    expect(second, first);
    expect(await repo.watchAll().first, hasLength(1));
  });

  test('rejects creating an attempt-backed paper without questions', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = ExamPaperRepository(db);

    await expectLater(
      repo.createPaperWithAttempt(
        paper: ExamPapersCompanion.insert(
          year: 2026,
          branch: 'test',
          session: 'test',
          title: 'فارغ',
        ),
        questions: const [],
        attemptTitle: 'محاولة فارغة',
      ),
      throwsArgumentError,
    );
    expect(await db.select(db.examPapers).get(), isEmpty);
  });

  test('rejects duplicate answers instead of rewriting history', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final paperRepo = ExamPaperRepository(db);
    final created = await paperRepo.createPaperWithAttempt(
      paper: ExamPapersCompanion.insert(
        year: 2026,
        branch: 'test',
        session: 'test',
        title: 'اختبار',
      ),
      questions: [
        (paperId) => ExamQuestionsCompanion.insert(
          paperId: paperId,
          questionNumber: 1,
          content: 'سؤال',
        ),
      ],
      attemptTitle: 'محاولة',
    );
    final repo = ExamAttemptRepository(db);
    expect(
      await repo.addAnswer(
        attemptId: created.attemptId,
        questionId: (await paperRepo.getQuestions(created.paperId)).single.id,
        correct: true,
      ),
      isTrue,
    );
    expect(
      await repo.addAnswer(
        attemptId: created.attemptId,
        questionId: (await paperRepo.getQuestions(created.paperId)).single.id,
        correct: false,
      ),
      isFalse,
    );
    expect(await repo.watchAnswers(created.attemptId).first, hasLength(1));
  });

  test('finish stores a bounded elapsed duration', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = ExamAttemptRepository(db);
    final id = await repo.start(title: 'محاولة', totalQuestions: 1);
    expect(await repo.finish(id, durationSeconds: 86400), 1);
    final attempt = await (db.select(db.examAttempts)
          ..where((t) => t.id.equals(id)))
        .getSingle();
    expect(attempt.finishedAt, isNotNull);
    expect(attempt.durationSeconds, inInclusiveRange(0, 86400));
  });

  test('clamps requested exam size to available questions', () {
    expect(ExamEngineService.clampQuestionCount(20, 7), 7);
    expect(ExamEngineService.clampQuestionCount(0, 7), 1);
    expect(ExamEngineService.clampQuestionCount(10, 0), 0);
  });

  test('selection is unique and deterministic for a seed', () {
    final questions = List.generate(
      8,
      (id) => Question(
        id: id + 1,
        subjectId: null,
        lessonId: null,
        question: 'س$id',
        answer: 'ج$id',
        optionsJson: null,
        explanation: null,
        source: null,
        difficulty: id.isEven ? 3 : 1,
        createdAt: DateTime(2026),
      ),
    );
    final first = ExamEngineService.selectAdaptive(
      questions,
      count: 5,
      seed: 11,
    );
    final second = ExamEngineService.selectAdaptive(
      questions,
      count: 5,
      seed: 11,
    );
    expect(first.map((q) => q.id), second.map((q) => q.id));
    expect(first.map((q) => q.id).toSet(), hasLength(5));
  });

  test('blueprint selection respects priority and difficulty buckets', () {
    final questions = List.generate(
      10,
      (id) => Question(
        id: id + 1,
        subjectId: null,
        lessonId: null,
        question: 'س$id',
        answer: 'ج$id',
        optionsJson: null,
        explanation: null,
        source: null,
        difficulty: id < 3 ? 1 : id < 6 ? 2 : 3,
        createdAt: DateTime(2026),
      ),
    );
    final blueprint = ExamEngineService.buildBlueprint(
      totalQuestions: 8,
      priorityCount: 2,
    );
    final selected = ExamEngineService.selectAdaptiveWithBlueprint(
      questions,
      blueprint: blueprint,
      seed: 5,
      priorityQuestionIds: {1, 2},
    );
    expect(selected, hasLength(8));
    expect(selected.take(2).map((q) => q.id).toSet(), {1, 2});
    expect(selected.map((q) => q.id).toSet(), hasLength(8));
  });

  test('score never exceeds 100 and respects answer bounds', () {
    expect(
      ExamEngineService.scorePercent(correct: 12, answered: 10, total: 10),
      100,
    );
    expect(
      ExamEngineService.scorePercent(correct: -1, answered: 2, total: 10),
      0,
    );
    expect(
      ExamEngineService.scorePercent(correct: 3, answered: 5, total: 0),
      0,
    );
  });

  test('exam result consistency rejects impossible states', () {
    expect(
      ExamEngineService.isConsistentResult(
        correct: 3,
        answered: 5,
        total: 10,
      ),
      isTrue,
    );
    expect(
      ExamEngineService.isConsistentResult(
        correct: 6,
        answered: 5,
        total: 10,
      ),
      isFalse,
    );
    expect(
      ExamEngineService.isConsistentResult(
        correct: 2,
        answered: 11,
        total: 10,
      ),
      isFalse,
    );
  });

  test('selection prioritizes open-mistake questions before general difficulty', () {
    final questions = List.generate(
      6,
      (id) => Question(
        id: id + 1,
        subjectId: null,
        lessonId: null,
        question: 'س$id',
        answer: 'ج$id',
        optionsJson: null,
        explanation: null,
        source: null,
        difficulty: id < 2 ? 1 : 3,
        createdAt: DateTime(2026),
      ),
    );
    final selected = ExamEngineService.selectAdaptive(
      questions,
      count: 3,
      seed: 7,
      priorityQuestionIds: {1, 2},
    );
    expect(selected.take(2).map((q) => q.id).toSet(), {1, 2});
    expect(selected.map((q) => q.id).toSet(), hasLength(3));
  });

  test('selection prefers harder questions when enough are available', () {
    final questions = List.generate(
      6,
      (id) => Question(
        id: id + 1,
        subjectId: null,
        lessonId: null,
        question: 'س$id',
        answer: 'ج$id',
        optionsJson: null,
        explanation: null,
        source: null,
        difficulty: id < 3 ? 3 : 1,
        createdAt: DateTime(2026),
      ),
    );
    final selected = ExamEngineService.selectAdaptive(
      questions,
      count: 3,
      seed: 4,
    );
    expect(selected.every((q) => q.difficulty >= 2), isTrue);
  });
}
