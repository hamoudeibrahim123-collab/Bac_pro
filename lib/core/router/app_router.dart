import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/dashboard/dashboard_screen.dart';
import '../../features/ai/ai_screen.dart';
import '../../features/pomodoro/pomodoro_screen.dart';
import '../../features/reviews/reviews_screen.dart';
import '../../features/flashcards/flashcards_screen.dart';
import '../../features/questions/questions_screen.dart';
import '../../features/mistakes/mistakes_screen.dart';
import '../../features/curriculum/curriculum_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/exams/exam_papers_screen.dart';
import '../../features/statistics_screen.dart';
import '../../features/gpa_screen.dart';
import '../../features/goals_screen.dart';
import '../../features/notes/notes_screen.dart';
import '../../features/formulas/formulas_screen.dart';
import '../../features/calendar_screen.dart';
import '../../features/study/smart_study_screen.dart';
import '../../features/ai/smart_tutor_screen.dart';
import '../../features/exams/smart_exam_screen.dart';
import '../../features/subjects/subjects_screen.dart';
import '../../features/subjects/subject_detail_screen.dart';
import '../../features/subjects/lesson_detail_screen.dart';
import '../../features/tasks/tasks_screen.dart';
import '../../features/auth/auth_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/exams/diagnostic_exam_screen.dart';
import '../../features/exams/subject_level_assessment_screen.dart';
import '../../features/settings/security_screen.dart';
import '../../features/gamification/gamification_screen.dart';
import '../../features/learning_report/learning_report_screen.dart';
import '../widgets/app_shell.dart';

class AppRoutes {
  static const onboarding = '/onboarding';
  static const diagnostic = '/diagnostic';
  static const subjectAssessment = '/subject-assessment';
  static const dashboard = '/dashboard';
  static const subjects = '/subjects';
  static const tasks = '/tasks';
  static const pomodoro = '/pomodoro';
  static const settings = '/settings';
  static const reviews = '/reviews';
  static const flashcards = '/flashcards';
  static const questions = '/questions';
  static const mistakes = '/mistakes';
  static const curriculum = '/curriculum';
  static const ai = '/ai';
  static const exams = '/exams';
  static const statistics = '/statistics';
  static const gpa = '/gpa';
  static const goals = '/goals';
  static const calendar = '/calendar';
  static const auth = '/auth';
  static const smartStudy = '/smart-study';
  static const smartTutor = '/smart-tutor';
  static const security = '/security';
  static const smartExam = '/smart-exam';
  static const gamification = '/gamification';
  static const learningReport = '/learning-report';
  static const notes = '/notes';
  static const formulas = '/formulas';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.onboarding,
    routes: [
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.diagnostic,
        builder: (context, state) => const DiagnosticExamScreen(),
      ),
      GoRoute(
        path: AppRoutes.subjectAssessment,
        builder: (context, state) => const SubjectLevelAssessmentScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.subjects,
                builder: (context, state) => const SubjectsScreen(),
                routes: [
                  GoRoute(
                    path: ':subjectId',
                    builder: (context, state) => SubjectDetailScreen(
                      subjectId: int.parse(state.pathParameters['subjectId']!),
                    ),
                    routes: [
                      GoRoute(
                        path: 'lessons/:lessonId',
                        builder: (context, state) => LessonDetailScreen(
                          subjectId: int.parse(
                            state.pathParameters['subjectId']!,
                          ),
                          lessonId: int.parse(
                            state.pathParameters['lessonId']!,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.tasks,
                builder: (context, state) => const TasksScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.pomodoro,
                builder: (context, state) => const PomodoroScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.reviews,
                builder: (context, state) => const ReviewsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.flashcards,
                builder: (context, state) => const FlashcardsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.questions,
                builder: (context, state) => const QuestionsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.mistakes,
                builder: (context, state) => const MistakesScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.curriculum,
        builder: (context, state) => const CurriculumScreen(),
      ),
      GoRoute(
        path: AppRoutes.ai,
        builder: (context, state) => const AIScreen(),
      ),
      GoRoute(
        path: AppRoutes.exams,
        builder: (context, state) => ExamPapersScreen(
          subjectId: int.tryParse(state.uri.queryParameters['subjectId'] ?? ''),
        ),
      ),
      GoRoute(
        path: AppRoutes.statistics,
        builder: (context, state) => const StatisticsScreen(),
      ),
      GoRoute(
        path: AppRoutes.gpa,
        builder: (context, state) => const GPAScreen(),
      ),
      GoRoute(
        path: AppRoutes.goals,
        builder: (context, state) => const GoalsScreen(),
      ),
      GoRoute(
        path: AppRoutes.calendar,
        builder: (context, state) => const CalendarScreen(),
      ),
      GoRoute(
        path: AppRoutes.auth,
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: AppRoutes.smartStudy,
        builder: (context, state) => const SmartStudyScreen(),
      ),
      GoRoute(
        path: AppRoutes.smartTutor,
        builder: (context, state) =>
            SmartTutorScreen(initialQuestion: state.uri.queryParameters['q']),
      ),
      GoRoute(
        path: AppRoutes.smartExam,
        builder: (context, state) => const SmartExamScreen(),
      ),
      GoRoute(
        path: AppRoutes.notes,
        builder: (context, state) => const NotesScreen(),
      ),
      GoRoute(
        path: AppRoutes.formulas,
        builder: (context, state) => const FormulasScreen(),
      ),
      GoRoute(
        path: AppRoutes.gamification,
        builder: (context, state) => const GamificationScreen(),
      ),
      GoRoute(
        path: AppRoutes.learningReport,
        builder: (context, state) => const LearningReportScreen(),
      ),
      GoRoute(
        path: AppRoutes.security,
        builder: (context, state) => const SecurityScreen(),
      ),
    ],
  );
});
