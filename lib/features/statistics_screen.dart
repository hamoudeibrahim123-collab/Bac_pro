import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_router.dart';

import '../../database/app_database.dart';
import '../../database/database_repositories.dart';
import 'mistakes/mistakes_repository.dart';

class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions =
        ref.watch(studySessionsProvider).value ?? const <StudySession>[];
    final tasks = ref.watch(tasksProvider).value ?? const <Task>[];
    final focus = sessions.where((s) => s.isFocusSession).toList();
    final subjects = ref.watch(subjectsProvider).value ?? const <Subject>[];
    final lessons = ref.watch(lessonsProvider).value ?? const <Lesson>[];
    final mistakes = ref.watch(mistakesProvider).value ?? const <Mistake>[];
    final attempts =
        ref.watch(examAttemptsProvider).value ?? const <ExamAttempt>[];
    final papers =
        ref.watch(examPapersDataProvider).value ?? const <ExamPaper>[];
    final total = focus.fold<int>(0, (sum, s) => sum + s.durationMinutes);
    final completed = tasks.where((t) => t.completed).length;
    final now = DateTime.now();
    final today = focus
        .where(
          (s) =>
              s.startedAt.year == now.year &&
              s.startedAt.month == now.month &&
              s.startedAt.day == now.day,
        )
        .fold<int>(0, (sum, s) => sum + s.durationMinutes);
    return Scaffold(
      appBar: AppBar(title: const Text('الإحصائيات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: _Stat(
                  'إجمالي التركيز',
                  '${total ~/ 60}س ${total % 60}د',
                  onTap: () => context.go(AppRoutes.pomodoro),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Stat(
                  'اليوم',
                  '${today}د',
                  onTap: () => context.go(AppRoutes.pomodoro),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  'الجلسات',
                  '${focus.length}',
                  onTap: () => context.push(AppRoutes.smartStudy),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Stat(
                  'المهام المكتملة',
                  '${completed}',
                  onTap: () => context.go(AppRoutes.tasks),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'الصورة الأكاديمية حسب المادة',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  if (subjects.isEmpty)
                    const Text('أضف مواد ودروساً لتظهر المقارنة الفعلية.')
                  else
                    ...subjects.map((subject) {
                      final subjectLessons = lessons
                          .where((l) => l.subjectId == subject.id)
                          .toList();
                      final mastery = subjectLessons.isEmpty
                          ? 0
                          : (subjectLessons.fold<int>(
                                      0,
                                      (sum, lesson) => sum + lesson.mastery,
                                    ) /
                                    subjectLessons.length)
                                .round()
                                .clamp(0, 100);
                      final studyMinutes = focus
                          .where((s) => s.subjectId == subject.id)
                          .fold<int>(0, (sum, s) => sum + s.durationMinutes);
                      final openMistakes = mistakes
                          .where(
                            (m) => m.subjectId == subject.id && m.mastery < 80,
                          )
                          .length;
                      final subjectPaperIds = papers
                          .where((paper) => paper.subjectId == subject.id)
                          .map((paper) => paper.id)
                          .toSet();
                      final subjectAttempts = attempts.where(
                        (a) =>
                            a.paperId != null &&
                            subjectPaperIds.contains(a.paperId) &&
                            a.finishedAt != null &&
                            a.answeredQuestions > 0,
                      );
                      final examAnswered = subjectAttempts.fold<int>(
                        0,
                        (sum, attempt) => sum + attempt.answeredQuestions,
                      );
                      final examCorrect = subjectAttempts.fold<int>(
                        0,
                        (sum, attempt) => sum + attempt.correctQuestions,
                      );
                      final examAccuracy = examAnswered == 0
                          ? null
                          : (examCorrect / examAnswered * 100).round();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Card(
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            onTap: () =>
                                context.push(AppRoutes.subject(subject.id)),
                            title: Text(
                              subject.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const SizedBox(height: 5),
                                Text(
                                  'إتقان ' +
                                      mastery.toString() +
                                      '% • دراسة ' +
                                      studyMinutes.toString() +
                                      'د • أخطاء مفتوحة ' +
                                      openMistakes.toString() +
                                      (examAccuracy == null
                                          ? ''
                                          : ' • دقة الامتحانات ' +
                                                examAccuracy.toString() +
                                                '%'),
                                ),
                                const SizedBox(height: 5),
                                LinearProgressIndicator(
                                  value: mastery / 100,
                                  minHeight: 7,
                                ),
                              ],
                            ),
                            trailing: const Icon(Icons.chevron_left_rounded),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'آخر 7 أيام',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  ...List.generate(7, (i) {
                    final day = DateTime(
                      now.year,
                      now.month,
                      now.day,
                    ).subtract(Duration(days: 6 - i));
                    final m = focus
                        .where(
                          (s) =>
                              s.startedAt.year == day.year &&
                              s.startedAt.month == day.month &&
                              s.startedAt.day == day.day,
                        )
                        .fold<int>(0, (sum, s) => sum + s.durationMinutes);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 70,
                            child: Text('${day.day}/${day.month}'),
                          ),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: (m / 180).clamp(0, 1).toDouble(),
                              minHeight: 8,
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(width: 40, child: Text('${m}د')),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String title, value;
  final VoidCallback? onTap;
  const _Stat(this.title, this.value, {this.onTap});
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(title),
          ],
        ),
      ),
    ),
  );
}
