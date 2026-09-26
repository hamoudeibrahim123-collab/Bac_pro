import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../database/database_repositories.dart';
import '../exams/exam_attempt_repository.dart';
import '../../core/services/gamification/gamification_service.dart';

class GamificationScreen extends ConsumerWidget {
  const GamificationScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final minutes = ref.watch(totalStudyMinutesProvider).value ?? 0;
    final completed = ref.watch(completedTasksCountProvider).value ?? 0;
    final streak = ref.watch(studyStreakProvider);
    final longestStreak = ref.watch(longestStudyStreakProvider);
    return StreamBuilder(
      stream: ref.watch(examAttemptRepositoryProvider).watchAll(),
      builder: (context, snap) {
        final attempts = snap.data ?? const [];
        final finished = attempts.where((x) => x.finishedAt != null).toList();
        final correct = finished.fold<int>(0, (s, x) => s + x.correctQuestions);
        final answered = finished.fold<int>(
          0,
          (s, x) => s + x.answeredQuestions,
        );
        final snapshot = GamificationService.snapshot(
          studyMinutes: minutes,
          completedTasks: completed,
          examAttempts: finished.length,
          correctAnswers: correct,
          answeredAnswers: answered,
          currentStreak: streak,
          longestStreak: longestStreak,
        );
        final badges = GamificationService.badges(snapshot);
        return Scaffold(
          appBar: AppBar(title: const Text('إنجازاتك')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        'المستوى ${snapshot.level}',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(value: snapshot.levelProgress),
                      const SizedBox(height: 8),
                      Text(
                        '${snapshot.points} نقطة • ${snapshot.pointsIntoLevel}/100 للمستوى التالي',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.timer),
                      title: Text('${snapshot.studyMinutes} دقيقة دراسة'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.task_alt),
                      title: Text('${snapshot.completedTasks} مهمة مكتملة'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.local_fire_department),
                      title: Text('${snapshot.currentStreak} أيام متتالية'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.emoji_events_outlined),
                      title: Text('أطول سلسلة: ${snapshot.longestStreak} أيام'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.assignment),
                      title: Text('${snapshot.examAttempts} محاكاة مكتملة'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.check_circle),
                      title: Text(
                        snapshot.accuracy == null
                            ? 'لا توجد دقة امتحانية بعد'
                            : 'الدقة ${((snapshot.accuracy ?? 0) * 100).round()}%',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => context.go(AppRoutes.pomodoro),
                        icon: const Icon(Icons.timer_outlined),
                        label: const Text('ابدأ جلسة'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => context.go(AppRoutes.tasks),
                        icon: const Icon(Icons.task_alt_outlined),
                        label: const Text('أنجز مهمة'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.push(AppRoutes.smartStudy),
                        icon: const Icon(Icons.auto_awesome_outlined),
                        label: const Text('الخطة الذكية'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'الشارات',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (badges.isEmpty)
                        const Text('أكمل جلسة دراسة أو مهمة لفتح أول شارة.')
                      else
                        ...badges.map(
                          (b) => ListTile(
                            leading: const Icon(Icons.workspace_premium),
                            title: Text(b),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
