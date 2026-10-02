import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../lib/database/app_database.dart';
import '../lib/features/exams/exam_attempt_repository.dart';

void main() {
  late AppDatabase db;
  late ExamAttemptRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = ExamAttemptRepository(db);
  });

  tearDown(() async => db.close());

  test('valid answer and learning outcome commit together', () async {
    final sourceId = await db
        .into(db.questions)
        .insert(QuestionsCompanion.insert(question: 'سؤال', answer: 'أ'));
    final paperId = await db
        .into(db.examPapers)
        .insert(
          ExamPapersCompanion.insert(
            year: 2026,
            branch: 'smart',
            session: 'adaptive',
            title: 'اختبار',
          ),
        );
    final attemptId = await db
        .into(db.examAttempts)
        .insert(
          ExamAttemptsCompanion.insert(
            paperId: Value(paperId),
            title: 'اختبار',
            totalQuestions: 1,
            startedAt: DateTime.now(),
          ),
        );
    final examQuestionId = await db
        .into(db.examQuestions)
        .insert(
          ExamQuestionsCompanion.insert(
            paperId: paperId,
            sourceQuestionId: Value(sourceId),
            questionNumber: 1,
            content: 'سؤال',
          ),
        );
    final source = await (db.select(
      db.questions,
    )..where((q) => q.id.equals(sourceId))).getSingle();

    final saved = await repository.addAnswerWithOutcome(
      attemptId: attemptId,
      examQuestionId: examQuestionId,
      sourceQuestion: source,
      correct: false,
    );

    expect(saved, isTrue);
    expect(await db.select(db.examAttemptAnswers).get(), hasLength(1));
    expect(await db.select(db.mistakes).get(), hasLength(1));
    expect(await db.select(db.reviews).get(), hasLength(1));
  });

  test('answer outcome rejects an exam question from another source', () async {
    final sourceA = await db
        .into(db.questions)
        .insert(QuestionsCompanion.insert(question: 'سؤال أ', answer: 'أ'));
    final sourceB = await db
        .into(db.questions)
        .insert(QuestionsCompanion.insert(question: 'سؤال ب', answer: 'ب'));
    final paperId = await db
        .into(db.examPapers)
        .insert(
          ExamPapersCompanion.insert(
            year: 2026,
            branch: 'smart',
            session: 'adaptive',
            title: 'اختبار',
          ),
        );
    final attemptId = await db
        .into(db.examAttempts)
        .insert(
          ExamAttemptsCompanion.insert(
            paperId: Value(paperId),
            title: 'اختبار',
            totalQuestions: 1,
            startedAt: DateTime.now(),
          ),
        );
    final examQuestionId = await db
        .into(db.examQuestions)
        .insert(
          ExamQuestionsCompanion.insert(
            paperId: paperId,
            sourceQuestionId: Value(sourceA),
            questionNumber: 1,
            content: 'سؤال أ',
          ),
        );
    final source = await (db.select(
      db.questions,
    )..where((q) => q.id.equals(sourceB))).getSingle();

    final saved = await repository.addAnswerWithOutcome(
      attemptId: attemptId,
      examQuestionId: examQuestionId,
      sourceQuestion: source,
      correct: true,
    );

    expect(saved, isFalse);
    expect(await db.select(db.examAttemptAnswers).get(), isEmpty);
  });
}
