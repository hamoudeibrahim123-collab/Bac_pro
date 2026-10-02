import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/database/database_provider.dart';
import 'package:bac_pro/features/ai/ai_screen.dart';
import 'package:bac_pro/core/services/ai/ai_engine_provider.dart';
import 'package:bac_pro/core/services/ai/local_llm_service.dart';
import 'package:bac_pro/features/ai/smart_tutor_screen.dart';
import 'package:bac_pro/features/calendar_screen.dart';
import 'package:bac_pro/features/curriculum/curriculum_screen.dart';
import 'package:bac_pro/features/dashboard/dashboard_screen.dart';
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
  _smoke('dashboard', () => const DashboardScreen());
  _smoke('subjects', () => const SubjectsScreen());
  _smoke('tasks', () => const TasksScreen());
  _smoke('pomodoro', () => const PomodoroScreen());
  _smoke('settings', () => const SettingsScreen());
  _smoke('reviews', () => const ReviewsScreen());
  _smoke('flashcards', () => const FlashcardsScreen());
  _smoke('questions', () => const QuestionsScreen());
  _smoke('mistakes', () => const MistakesScreen());
  _smoke('curriculum', () => const CurriculumScreen());
  _smoke('ai', () => const AIScreen());
  _smoke('exams', () => const ExamPapersScreen());
  _smoke('statistics', () => const StatisticsScreen());
  _smoke('gpa', () => const GPAScreen());
  _smoke('goals', () => const GoalsScreen());
  _smoke('calendar', () => const CalendarScreen());
  _smoke('smart-study', () => const SmartStudyScreen());
  _smoke('smart-tutor', () => const SmartTutorScreen());
  _smoke('smart-exam', () => const SmartExamScreen());
  _smoke('notes', () => const NotesScreen());
  _smoke('formulas', () => const FormulasScreen());
  _smoke('gamification', () => const GamificationScreen());
  _smoke('learning-report', () => const LearningReportScreen());
  _smoke('security', () => const SecurityScreen());
  _smoke('diagnostic', () => const DiagnosticExamScreen());
  _smoke('subject-assessment', () => const SubjectLevelAssessmentScreen());
}

void _smoke(String name, Widget Function() builder) {
  testWidgets('screen smoke: $name', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final db = AppDatabase(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        localLLMServiceProvider.overrideWith((ref) => _SmokeLLMService()),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      container.dispose();
      await db.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: builder()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      tester.takeException(),
      isNull,
      reason: 'Screen $name threw during initial render',
    );
  });
}

class _SmokeLLMService extends LocalLLMService {
  @override
  Future<void> dispose() async {}
}
