import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/features/mistakes/mistakes_repository.dart';

void main() {
  test('stores every practice outcome as immutable evidence', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final subjectId = await db.into(db.subjects).insert(
      SubjectsCompanion.insert(name: 'فيزياء'),
    );
    final lessonId = await db.into(db.lessons).insert(
      LessonsCompanion.insert(subjectId: subjectId, title: 'الحركة'),
    );
    final questionId = await db.into(db.questions).insert(
      QuestionsCompanion.insert(
        subjectId: Value(subjectId),
        lessonId: Value(lessonId),
        question: 'ما قانون السرعة؟',
        answer: 'v = d/t',
        difficulty: const Value(3),
      ),
    );
    final question = await (db.select(db.questions)
          ..where((row) => row.id.equals(questionId)))
        .getSingle();
    final actions = MistakesActions(db);
    final timestamp = DateTime(2026, 11, 14, 10);

    await actions.recordQuestionOutcome(
      question: question,
      correct: false,
      source: 'diagnostic',
      responseText: 'v = d × t',
      responseTimeSeconds: 19,
      conceptTag: 'السرعة المتوسطة',
      hintsUsed: 2,
      confidence: 2,
      errorCategory: 'formula_selection',
      occurredAt: timestamp,
    );
    await actions.recordQuestionOutcome(
      question: question,
      correct: true,
      source: 'practice',
      responseTimeSeconds: 8,
      confidence: 5,
      occurredAt: timestamp.add(const Duration(minutes: 2)),
    );

    final rows = await db.customSelect(
      'SELECT * FROM practice_attempts ORDER BY id',
    ).get();
    expect(rows, hasLength(2));
    expect(rows.first.data['is_correct'], 0);
    expect(rows.first.data['source'], 'diagnostic');
    expect(rows.first.data['response_text'], 'v = d × t');
    expect(rows.first.data['response_time_seconds'], 19);
    expect(rows.first.data['concept_tag'], 'السرعة المتوسطة');
    expect(rows.first.data['hints_used'], 2);
    expect(rows.first.data['confidence'], 2);
    expect(rows.first.data['error_category'], 'formula_selection');
    expect(rows.last.data['is_correct'], 1);
    expect(rows.last.data['source'], 'practice');
  });

  test('rejects invalid evidence metadata before writing a row', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final questionId = await db.into(db.questions).insert(
      QuestionsCompanion.insert(question: 'سؤال', answer: 'جواب'),
    );
    final question = await (db.select(db.questions)
          ..where((row) => row.id.equals(questionId)))
        .getSingle();

    await expectLater(
      MistakesActions(db).recordQuestionOutcome(
        question: question,
        correct: true,
        confidence: 6,
      ),
      throwsArgumentError,
    );
    await expectLater(
      MistakesActions(db).recordQuestionOutcome(
        question: question,
        correct: true,
        source: 'unknown',
      ),
      throwsArgumentError,
    );
    expect(
      await db.customSelect('SELECT COUNT(*) AS total FROM practice_attempts')
          .getSingle()
          .then((row) => row.data['total']),
      0,
    );
  });
  test('preserves absent optional evidence fields as SQL null', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final questionId = await db.into(db.questions).insert(
      QuestionsCompanion.insert(question: 'سؤال مستقل', answer: 'جواب'),
    );
    final question = await (db.select(db.questions)
          ..where((row) => row.id.equals(questionId)))
        .getSingle();

    await MistakesActions(db).recordQuestionOutcome(
      question: question,
      correct: true,
      conceptTag: '   ',
      responseText: '   ',
      errorCategory: '   ',
    );

    final row = await db.customSelect(
      'SELECT subject_id, lesson_id, concept_tag, response_text, confidence, '
      'error_category FROM practice_attempts',
    ).getSingle();

    expect(row.data['subject_id'], isNull);
    expect(row.data['lesson_id'], isNull);
    expect(row.data['concept_tag'], isNull);
    expect(row.data['response_text'], isNull);
    expect(row.data['confidence'], isNull);
    expect(row.data['error_category'], isNull);
  });

}
