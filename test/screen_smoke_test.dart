import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/database/database_provider.dart';
import 'package:bac_pro/features/ai/ai_screen.dart';
import 'package:bac_pro/features/ai/smart_tutor_screen.dart';
import 'package:bac_pro/features/calendar_screen.dart';
import 'package:bac_pro/features/curriculum/curriculum_screen.dart';
import 'package:bac_pro/features/exams/diagnostic_exam_screen.dart';
import 'package:bac_pro/features/exams/exam_papers_screen.dart';
import 'package:bac_pro/features/exams/smart_exam_screen.dart';
import 'package:bac_pro/features/exams/subject_level_assessment_screen.dart';
import 'package:bac_pro/features/flashcards/flashcards_screen.dart';
import 'package:bac_pro/features/formulas/formulas_screen.dart';
import 'package:bac_pro/features/gamification/gamification_screen.dart';
import 'package:bac_pro/features/goals_screen.dart';
import 'package:bac_pro/features/gpa_screen.dart';
import 'package:bac_pro/features/learning_report/learning_report_screen.dart';
import 'package:bac_pro/features/mistakes/mistakes_screen.dart';
import 'package:bac_pro/features/notes/notes_screen.dart';
import 'package:bac_pro/features/pomodoro/pomodoro_screen.dart';
import 'package:bac_pro/features/questions/questions_screen.dart';
import 'package:bac_pro/features/reviews/reviews_screen.dart';
import 'package:bac_pro/features/settings/security_screen.dart';
import 'package:bac_pro/features/settings/settings_screen.dart';
import 'package:bac_pro/features/statistics_screen.dart';
import 'package:bac_pro/features/study/smart_study_screen.dart';
import 'package:bac_pro/features/subjects/subjects_screen.dart';
import 'package:bac_pro/features/tasks/tasks_screen.dart';

void main() {
  testWidgets('all primary route screens build without runtime exceptions', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final screens = <String, Widget Function()>{
      'subjects': () => const SubjectsScreen(),
      'tasks': () => const TasksScreen(),
      'pomodoro': () => const PomodoroScreen(),
      'settings': () => const SettingsScreen(),
      'reviews': () => const ReviewsScreen(),
      'flashcards': () => const FlashcardsScreen(),
      'questions': () => const QuestionsScreen(),
      'mistakes': () => const MistakesScreen(),
      'curriculum': () => const CurriculumScreen(),
      'ai': () => const AIScreen(),
      'exams': () => const ExamPapersScreen(),
      'statistics': () => const StatisticsScreen(),
      'gpa': () => const GPAScreen(),
      'goals': () => const GoalsScreen(),
      'calendar': () => const CalendarScreen(),
      'smart-study': () => const SmartStudyScreen(),
      'smart-tutor': () => const SmartTutorScreen(),
      'smart-exam': () => const SmartExamScreen(),
      'notes': () => const NotesScreen(),
      'formulas': () => const FormulasScreen(),
      'gamification': () => const GamificationScreen(),
      'learning-report': () => const LearningReportScreen(),
      'security': () => const SecurityScreen(),
      'diagnostic': () => const DiagnosticExamScreen(),
      'subject-assessment': () => const SubjectLevelAssessmentScreen(),
    };

    for (final entry in screens.entries) {
      final db = AppDatabase(NativeDatabase.memory());
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(home: entry.value()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          tester.takeException(),
          isNull,
          reason: 'Screen ${entry.key} threw during initial render',
        );
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await db.close();
      }
    }
  });
}
