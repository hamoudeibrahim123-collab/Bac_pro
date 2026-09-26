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
import '../../features/tasks/tasks_screen.dart';
import '../../features/auth/auth_screen.dart';
import '../../features/settings/security_screen.dart';
import '../../features/gamification/gamification_screen.dart';
import '../../database/app_database.dart';
import '../widgets/app_shell.dart';

class AppRoutes {
  static const dashboard = '/dashboard';
  static const subjects = '/subjects';
  static String subject(int id) => '/subjects/$id';
  static const tasks = '/tasks';
  static const pomodoro = '/pomodoro';
  static const settings = '/settings';
  static const reviews = '/dashboard/reviews';
  static const flashcards = '/dashboard/flashcards';
  static const questions = '/dashboard/questions';
  static const mistakes = '/dashboard/mistakes';
  static const curriculum = '/dashboard/curriculum';
  static const ai = '/dashboard/ai';
  static const exams = '/dashboard/exams';
  static const examSession = '/dashboard/exams/session';
  static const statistics = '/dashboard/statistics';
  static const gpa = '/dashboard/gpa';
  static const goals = '/dashboard/goals';
  static const calendar = '/dashboard/calendar';
  static const auth = '/auth';
  static const smartStudy = '/dashboard/smart-study';
  static const smartTutor = '/dashboard/smart-tutor';
  static const smartExam = '/dashboard/smart-exam';
  static const security = '/settings/security';
  static const gamification = '/dashboard/gamification';
  static const notes = '/dashboard/notes';
  static const formulas = '/dashboard/formulas';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.dashboard,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                builder: (context, state) => const DashboardScreen(),
                routes: [
                  GoRoute(
                    path: 'ai',
                    builder: (context, state) => AIScreen(
                      initialSubjectId: int.tryParse(
                        state.uri.queryParameters['subjectId'] ?? '',
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'smart-study',
                    builder: (context, state) => const SmartStudyScreen(),
                  ),
                  GoRoute(
                    path: 'smart-tutor',
                    builder: (context, state) => const SmartTutorScreen(),
                  ),
                  GoRoute(
                    path: 'smart-exam',
                    builder: (context, state) => const SmartExamScreen(),
                  ),
                  GoRoute(
                    path: 'reviews',
                    builder: (context, state) => const ReviewsScreen(),
                  ),
                  GoRoute(
                    path: 'flashcards',
                    builder: (context, state) => FlashcardsScreen(
                      initialSubjectId: int.tryParse(
                        state.uri.queryParameters['subjectId'] ?? '',
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'questions',
                    builder: (context, state) => QuestionsScreen(
                      initialSubjectId: int.tryParse(
                        state.uri.queryParameters['subjectId'] ?? '',
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'mistakes',
                    builder: (context, state) => const MistakesScreen(),
                  ),
                  GoRoute(
                    path: 'curriculum',
                    builder: (context, state) => const CurriculumScreen(),
                  ),
                  GoRoute(
                    path: 'exams',
                    builder: (context, state) => const ExamPapersScreen(),
                    routes: [
                      GoRoute(
                        path: 'session',
                        builder: (context, state) {
                          final paper = state.extra;
                          if (paper is! ExamPaper) {
                            return const ExamPapersScreen();
                          }
                          return ExamSessionScreen(paper: paper);
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'statistics',
                    builder: (context, state) => const StatisticsScreen(),
                  ),
                  GoRoute(
                    path: 'gpa',
                    builder: (context, state) => const GPAScreen(),
                  ),
                  GoRoute(
                    path: 'goals',
                    builder: (context, state) => const GoalsScreen(),
                  ),
                  GoRoute(
                    path: 'calendar',
                    builder: (context, state) => const CalendarScreen(),
                  ),
                  GoRoute(
                    path: 'gamification',
                    builder: (context, state) => const GamificationScreen(),
                  ),
                  GoRoute(
                    path: 'notes',
                    builder: (context, state) => const NotesScreen(),
                  ),
                  GoRoute(
                    path: 'formulas',
                    builder: (context, state) => const FormulasScreen(),
                  ),
                ],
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
                    builder: (context, state) {
                      final id = int.tryParse(
                        state.pathParameters['subjectId'] ?? '',
                      );
                      if (id == null) return const SubjectsScreen();
                      return SubjectDetailScreen(subjectId: id);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.tasks,
                builder: (context, state) {
                  final rawDate = state.uri.queryParameters['date'];
                  final date = rawDate == null
                      ? null
                      : DateTime.tryParse(rawDate);
                  return TasksScreen(
                    initialDueDate: date,
                    initialSubjectId: int.tryParse(
                      state.uri.queryParameters['subjectId'] ?? '',
                    ),
                    initialLessonId: int.tryParse(
                      state.uri.queryParameters['lessonId'] ?? '',
                    ),
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.pomodoro,
                builder: (context, state) {
                  final subjectId = int.tryParse(
                    state.uri.queryParameters['subjectId'] ?? '',
                  );
                  final lessonId = int.tryParse(
                    state.uri.queryParameters['lessonId'] ?? '',
                  );
                  return PomodoroScreen(
                    initialSubjectId: subjectId,
                    initialLessonId: lessonId,
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => const SettingsScreen(),
                routes: [
                  GoRoute(
                    path: 'security',
                    builder: (context, state) => const SecurityScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.auth,
        builder: (context, state) => const AuthScreen(),
      ),
    ],
  );
});
