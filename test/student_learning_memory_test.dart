import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bac_pro/core/services/ai/student_learning_memory.dart';
import 'package:bac_pro/database/app_database.dart';

void main() {
  test('learning context is derived from current durable records', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final now = DateTime(2026, 11, 13, 12);

    final subjectId = await db.into(db.subjects).insert(
      SubjectsCompanion.insert(name: 'رياضيات'),
    );
    final weakLessonId = await db.into(db.lessons).insert(
      LessonsCompanion.insert(
        subjectId: subjectId,
        title: 'المتتاليات',
        mastery: const drift.Value(25),
      ),
    );
    await db.into(db.lessons).insert(
      LessonsCompanion.insert(
        subjectId: subjectId,
        title: 'الدوال',
        mastery: const drift.Value(90),
      ),
    );
    final questionId = await db.into(db.questions).insert(
      QuestionsCompanion.insert(
        subjectId: drift.Value(subjectId),
        lessonId: drift.Value(weakLessonId),
        question: 'احسب الحد العام',
        answer: 'u(n)',
      ),
    );
    await db.into(db.mistakes).insert(
      MistakesCompanion.insert(
        questionId: drift.Value(questionId),
        subjectId: drift.Value(subjectId),
        lessonId: drift.Value(weakLessonId),
        category: const drift.Value('calculation'),
        mastery: const drift.Value(20),
        updatedAt: drift.Value(now),
      ),
    );
    await db.customStatement(
      'INSERT INTO practice_attempts '
      '(question_id, subject_id, lesson_id, source, is_correct, '
      'response_time_seconds, difficulty, hints_used, confidence, occurred_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        drift.Variable.withInt(questionId),
        drift.Variable.withInt(subjectId),
        drift.Variable.withInt(weakLessonId),
        drift.Variable.withString('practice'),
        drift.Variable.withInt(1),
        drift.Variable.withInt(12),
        drift.Variable.withInt(2),
        drift.Variable.withInt(0),
        drift.Variable.withInt(4),
        drift.Variable.withString(now.toIso8601String()),
      ],
    );
    await db.into(db.studySessions).insert(
      StudySessionsCompanion.insert(
        subjectId: drift.Value(subjectId),
        lessonId: drift.Value(weakLessonId),
        startedAt: now.subtract(const Duration(days: 1)),
        durationMinutes: 35,
      ),
    );

    final lessons = await db.select(db.lessons).get();
    final mistakes = await db.select(db.mistakes).get();
    final first = await StudentLearningMemory.context(
      db: db, lessons: lessons, mistakes: mistakes, attempts: const [], now: now,
    );
    expect(first, contains('المتتاليات'));
    expect(first, contains('25%'));
    expect(first, contains('الأخطاء غير المتقنة: 1'));
    expect(first, contains('35'));
    expect(first, contains('المتقنة (80% فأكثر): 1'));
    expect(first, contains('محاولات التدريب خلال آخر 45 يوماً في الدروس الحالية: 1'));
    expect(first, contains('الصحيحة: 1'));
    expect(first, contains('متوسط زمن الإجابة: 12 ثانية'));

    await (db.update(db.lessons)..where((lesson) => lesson.id.equals(weakLessonId)))
        .write(const LessonsCompanion(mastery: drift.Value(85)));
    final second = await StudentLearningMemory.context(
      db: db,
      lessons: await db.select(db.lessons).get(),
      mistakes: mistakes,
      attempts: const [],
      now: now,
    );
    expect(second, isNot(contains('المتتاليات: إتقان 25%')));
    expect(second, contains('المتقنة (80% فأكثر): 2'));
  });

  test('empty history is described as missing evidence, not failure', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final context = await StudentLearningMemory.context(
      db: db, lessons: const [], mistakes: const [], attempts: const [],
      now: DateTime(2026, 11, 13),
    );
    expect(context, contains('لا توجد بيانات كافية'));
    expect(context, contains('غياب البيانات دليلاً على ضعف الطالب'));
  });
}
