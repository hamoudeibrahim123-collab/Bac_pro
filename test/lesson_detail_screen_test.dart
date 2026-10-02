import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/database/database_provider.dart';
import 'package:bac_pro/database/database_repositories.dart';
import 'package:bac_pro/features/subjects/lesson_detail_screen.dart';

void main() {
  testWidgets('lesson detail connects learning resources to the lesson', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final subjectId = await db
        .into(db.subjects)
        .insert(SubjectsCompanion.insert(name: 'الرياضيات'));
    final lessonId = await db
        .into(db.lessons)
        .insert(
          LessonsCompanion.insert(
            subjectId: subjectId,
            title: 'المعادلات',
            description: const Value('محتوى الدرس التجريبي'),
            mastery: const Value(65),
          ),
        );
    await db
        .into(db.tasks)
        .insert(
          TasksCompanion.insert(
            title: 'حل تمرين',
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
          ),
        );
    await db
        .into(db.flashcards)
        .insert(
          FlashcardsCompanion.insert(
            front: 'ما هي المعادلة؟',
            back: 'مساواة بين تعبيرين.',
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
          ),
        );
    await db
        .into(db.questions)
        .insert(
          QuestionsCompanion.insert(
            question: 'حل x + 1 = 2',
            answer: 'x = 1',
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
          ),
        );
    await db
        .into(db.notes)
        .insert(
          NotesCompanion.insert(
            title: 'ملاحظة',
            content: 'تذكّر ترتيب الخطوات.',
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
          ),
        );
    await db
        .into(db.formulas)
        .insert(
          FormulasCompanion.insert(
            name: 'قاعدة',
            expression: 'a + b',
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
          ),
        );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: LessonDetailScreen(subjectId: subjectId, lessonId: lessonId),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('المعادلات'), findsWidgets);
    expect(find.text('محتوى الدرس التجريبي'), findsOneWidget);

    await tester.tap(find.text('المهام'));
    await tester.pumpAndSettle();
    expect(find.text('حل تمرين'), findsOneWidget);

    await tester.tap(find.text('البطاقات'));
    await tester.pumpAndSettle();
    expect(find.text('ما هي المعادلة؟'), findsOneWidget);

    await tester.tap(find.text('الأسئلة'));
    await tester.pumpAndSettle();
    expect(find.text('حل x + 1 = 2'), findsOneWidget);

    await tester.tap(find.text('الملاحظات والقوانين'));
    await tester.pumpAndSettle();
    expect(find.text('ملاحظة'), findsOneWidget);
    expect(find.text('قاعدة'), findsOneWidget);
  });
}
