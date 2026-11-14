import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bac_pro/core/services/branch_scoped_repositories.dart';
import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/features/mistakes/mistakes_repository.dart';
import 'package:bac_pro/features/questions/questions_screen.dart';

Future<(AppDatabase, Question)> _question({
  required bool multipleChoice,
}) async {
  final db = AppDatabase(NativeDatabase.memory());
  final subjectId = await db.into(db.subjects).insert(
    SubjectsCompanion.insert(name: 'رياضيات'),
  );
  final lessonId = await db.into(db.lessons).insert(
    LessonsCompanion.insert(
      subjectId: subjectId,
      title: 'المعادلات',
      mastery: const Value(50),
    ),
  );
  final questionId = await db.into(db.questions).insert(
    QuestionsCompanion.insert(
      subjectId: Value(subjectId),
      lessonId: Value(lessonId),
      question: 'ما ناتج ٢ + ٢؟',
      answer: '٤',
      optionsJson: Value(multipleChoice ? jsonEncode(['٣', '٤']) : null),
    ),
  );
  final question = await (db.select(db.questions)
        ..where((item) => item.id.equals(questionId)))
      .getSingle();
  return (db, question);
}

void main() {
  testWidgets(
    'records a correct multiple-choice answer as correct',
    (tester) async {
      final (db, question) = await _question(multipleChoice: true);
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            branchQuestionsProvider.overrideWith(
              (ref) => Stream.value([question]),
            ),
            mistakesActionsProvider.overrideWithValue(MistakesActions(db)),
          ],
          child: const MaterialApp(home: QuestionsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('٤'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تحقق من الإجابة'));
      await tester.pumpAndSettle();

      final lesson = await (db.select(db.lessons)
            ..where((item) => item.id.equals(question.lessonId!)))
          .getSingle();
      expect(lesson.mastery, greaterThan(50));
      expect(await db.select(db.mistakes).get(), isEmpty);
    },
  );

  testWidgets('records a correct self-assessed answer', (tester) async {
    final (db, question) = await _question(multipleChoice: false);
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          branchQuestionsProvider.overrideWith(
            (ref) => Stream.value([question]),
          ),
          mistakesActionsProvider.overrideWithValue(MistakesActions(db)),
        ],
        child: const MaterialApp(home: QuestionsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('إظهار الإجابة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عرفتها'));
    await tester.pumpAndSettle();

    final lesson = await (db.select(db.lessons)
          ..where((item) => item.id.equals(question.lessonId!)))
        .getSingle();
    expect(lesson.mastery, greaterThan(50));
    expect(await db.select(db.mistakes).get(), isEmpty);
  });
}
