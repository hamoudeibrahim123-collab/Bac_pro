import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/database/database_provider.dart';
import 'package:bac_pro/database/database_repositories.dart';
import 'package:bac_pro/features/subjects/subject_detail_screen.dart';

void main() {
  testWidgets('subject workspace connects study, exams, reviews and mistakes', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final subjectId = await db
        .into(db.subjects)
        .insert(SubjectsCompanion.insert(name: 'الفيزياء'));

    final lessonId = await db
        .into(db.lessons)
        .insert(
          LessonsCompanion.insert(
            subjectId: subjectId,
            title: 'الحركة',
            mastery: const Value(70),
          ),
        );

    await db
        .into(db.studySessions)
        .insert(
          StudySessionsCompanion.insert(
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            startedAt: DateTime.now(),
            durationMinutes: 90,
            isFocusSession: const Value(true),
          ),
        );

    await db
        .into(db.flashcards)
        .insert(
          FlashcardsCompanion.insert(
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            front: 'قانون السرعة',
            back: 'v = d / t',
          ),
        );

    await db
        .into(db.notes)
        .insert(
          NotesCompanion.insert(
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            title: 'ملاحظة الفيزياء',
            content: 'انتبه للوحدات.',
          ),
        );

    await db
        .into(db.formulas)
        .insert(
          FormulasCompanion.insert(
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            name: 'السرعة',
            expression: 'v = d / t',
          ),
        );

    final questionId = await db
        .into(db.questions)
        .insert(
          QuestionsCompanion.insert(
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            question: 'ما وحدة السرعة؟',
            answer: 'm/s',
          ),
        );

    final paperId = await db
        .into(db.examPapers)
        .insert(
          ExamPapersCompanion.insert(
            year: 2026,
            branch: 'علمي',
            subjectId: Value(subjectId),
            session: 'الدورة الأولى',
            title: 'امتحان الفيزياء',
          ),
        );

    await db
        .into(db.examQuestions)
        .insert(
          ExamQuestionsCompanion.insert(
            paperId: paperId,
            sourceQuestionId: Value(questionId),
            questionNumber: 1,
            content: 'ما وحدة السرعة؟',
            lessonId: Value(lessonId),
          ),
        );

    await db
        .into(db.examAttempts)
        .insert(
          ExamAttemptsCompanion.insert(
            paperId: Value(paperId),
            title: 'امتحان الفيزياء',
            totalQuestions: 1,
            correctQuestions: const Value(0),
            answeredQuestions: const Value(1),
            startedAt: DateTime.now(),
            finishedAt: Value(DateTime.now()),
          ),
        );

    await db
        .into(db.mistakes)
        .insert(
          MistakesCompanion.insert(
            questionId: Value(questionId),
            subjectId: Value(subjectId),
            lessonId: Value(lessonId),
            category: const Value('exam_question'),
            note: const Value('نسيت الوحدة'),
            mastery: const Value(20),
          ),
        );

    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    expect(
      await container.read(subjectStudyMinutesProvider(subjectId).future),
      90,
    );
    expect(
      await container.read(subjectAcademicYearMinutesProvider(subjectId).future),
      90,
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: SubjectDetailScreen(subjectId: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('الفيزياء'), findsWidgets);
    expect(find.text('هذه السنة الدراسية'), findsOneWidget);
    expect(find.text('1س 30د'), findsWidgets);
    expect(find.text('دقة الامتحانات'), findsOneWidget);
    expect(find.text('0%'), findsWidgets);

    await tester.tap(find.text('الدروس'));
    await tester.pumpAndSettle();
    expect(find.text('الحركة'), findsOneWidget);
    expect(find.text('1 سؤال امتحاني'), findsOneWidget);
    expect(find.text('1 أخطاء'), findsOneWidget);

    await tester.tap(find.text('الامتحانات'));
    await tester.pumpAndSettle();
    expect(find.text('امتحان الفيزياء'), findsWidgets);

    await tester.tap(find.text('الملاحظات والقوانين'));
    await tester.pumpAndSettle();
    expect(find.text('ملاحظة الفيزياء'), findsOneWidget);
    expect(find.text('السرعة'), findsOneWidget);

    await tester.tap(find.text('الأخطاء'));
    await tester.pumpAndSettle();
    expect(find.text('نسيت الوحدة'), findsOneWidget);
  });
}
