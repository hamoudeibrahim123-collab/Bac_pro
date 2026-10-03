import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/database/database_provider.dart';
import 'package:bac_pro/features/ai/ai_screen.dart';
import 'package:bac_pro/core/services/ai/ai_engine_provider.dart';
import 'package:bac_pro/core/services/ai/ai_engine.dart';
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
  _smoke('ai', () => const AIScreen(), ai: true);
  _smoke('exams', () => const ExamPapersScreen());
  _smoke('statistics', () => const StatisticsScreen());
  _smoke('gpa', () => const GPAScreen());
  _smoke('goals', () => const GoalsScreen());
  _smoke('calendar', () => const CalendarScreen());
  _smoke('smart-study', () => const SmartStudyScreen());
  _smoke('smart-tutor', () => const SmartTutorScreen(), ai: true);
  _smoke('smart-exam', () => const SmartExamScreen());
  _smoke('notes', () => const NotesScreen());
  _smoke('formulas', () => const FormulasScreen());
  _smoke('gamification', () => const GamificationScreen());
  _smoke('learning-report', () => const LearningReportScreen());
  _smoke('security', () => const SecurityScreen());
  _smoke('diagnostic', () => const DiagnosticExamScreen());
  _smoke('subject-assessment', () => const SubjectLevelAssessmentScreen());
}

void _smoke(String name, Widget Function() builder, {bool ai = false}) {
  testWidgets('screen smoke: $name', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await db.close();
      // Drift stream shutdown schedules a zero-duration timer. Pump once more
      // after closing the database so flutter_test can observe its completion.
      await tester.pump();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          localLLMServiceProvider.overrideWithValue(_SmokeLLMService()),
          if (ai) localAIEngineProvider.overrideWithValue(_SmokeAIEngine()),
        ],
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

class _SmokeAIEngine implements AIEngine {
  @override
  Future<String> summarize(
    String input, {
    void Function(String token)? onToken,
  }) async => '';

  @override
  Future<String> generateQuestions(
    String subject, {
    void Function(String token)? onToken,
  }) async => '';

  @override
  Future<String> generateFlashcards(
    String subject, {
    void Function(String token)? onToken,
  }) async => '';

  @override
  Future<String> explainMistake(
    String mistake, {
    void Function(String token)? onToken,
  }) async => '';

  @override
  Future<String> adaptDifficulty(
    String performanceSummary, {
    void Function(String token)? onToken,
  }) async => '';

  @override
  Future<String> answerFromCurriculum(
    String question,
    String context, {
    void Function(String token)? onToken,
  }) async => '';

  @override
  Future<List<Map<String, dynamic>>> generateQuestionsStructured(
    String content,
  ) async => [];

  @override
  Future<List<Map<String, dynamic>>> generateFlashcardsStructured(
    String content,
  ) async => [];

  @override
  Future<void> stop() async {}
}
