import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../database/database_repositories.dart';
import '../../core/router/app_router.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjects = ref.watch(subjectsCountProvider);
    final lessons = ref.watch(lessonsCountProvider);
    final tasks = ref.watch(tasksCountProvider);
    final completed = ref.watch(completedTasksCountProvider);
    final minutes = ref.watch(totalStudyMinutesProvider);
    final streak = ref.watch(studyStreakProvider);
    final todayMinutes = ref.watch(todayStudyMinutesProvider);
    final pending = ref.watch(pendingTasksProvider);
    final overdue = ref.watch(overdueTasksProvider);
    final recommendations = ref.watch(smartRecommendationsProvider);
    final dueCards = ref.watch(dueFlashcardsCountProvider);
    final openMistakes = ref.watch(openMistakesCountProvider);
    final examAccuracy = ref.watch(completedExamAccuracyProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('باك — نظام الدراسة الذكي'),
        actions: [
          IconButton(
            onPressed: () => context.push(AppRoutes.ai),
            icon: const Icon(Icons.psychology_outlined),
            tooltip: 'الذكاء الاصطناعي',
          ),
          IconButton(
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'الإعدادات',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(subjectsCountProvider);
          ref.invalidate(lessonsCountProvider);
          ref.invalidate(tasksCountProvider);
          ref.invalidate(completedTasksCountProvider);
          ref.invalidate(totalStudyMinutesProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _WelcomeCard(streak: streak),
            const SizedBox(height: 14),
            _QuickPulse(
              todayMinutes: todayMinutes,
              dueCards: dueCards,
              openMistakes: openMistakes,
              onStudy: () => context.push(AppRoutes.smartStudy),
              onReview: () => context.push(AppRoutes.reviews),
              onTutor: () => context.push(AppRoutes.smartTutor),
            ),
            const SizedBox(height: 18),
            Text(
              'ملخصك الدراسي',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.35,
              children: [
                _StatCard(
                  icon: Icons.menu_book,
                  title: 'المواد',
                  value: subjects.when(
                    data: (v) => '$v',
                    loading: () => '…',
                    error: (_, __) => '-',
                  ),
                  onTap: () => context.go(AppRoutes.subjects),
                ),
                _StatCard(
                  icon: Icons.auto_stories,
                  title: 'الدروس',
                  value: lessons.when(
                    data: (v) => '$v',
                    loading: () => '…',
                    error: (_, __) => '-',
                  ),
                  onTap: () => context.go(AppRoutes.subjects),
                ),
                _StatCard(
                  icon: Icons.task_alt,
                  title: 'المهام المكتملة',
                  value: completed.when(
                    data: (v) => '$v',
                    loading: () => '…',
                    error: (_, __) => '-',
                  ),
                  onTap: () => context.go(AppRoutes.tasks),
                ),
                _StatCard(
                  icon: Icons.schedule,
                  title: 'وقت الدراسة',
                  value: minutes.when(
                    data: (v) => '${v ~/ 60}س ${v % 60}د',
                    loading: () => '…',
                    error: (_, __) => '-',
                  ),
                  onTap: () => context.push(AppRoutes.smartStudy),
                ),
                _StatCard(
                  icon: Icons.local_fire_department_outlined,
                  title: 'أيام متتالية',
                  value: '$streak',
                  onTap: () => context.push(AppRoutes.gamification),
                ),
                _StatCard(
                  icon: Icons.timer_outlined,
                  title: 'دراسة اليوم',
                  value: '${todayMinutes}د',
                  onTap: () => context.go(AppRoutes.pomodoro),
                ),
                _StatCard(
                  icon: Icons.style_outlined,
                  title: 'بطاقات مستحقة',
                  value: dueCards.when(
                    data: (v) => v.toString(),
                    loading: () => '…',
                    error: (_, __) => '-',
                  ),
                  onTap: () => context.push(AppRoutes.reviews),
                ),
                _StatCard(
                  icon: Icons.error_outline,
                  title: 'أخطاء مفتوحة',
                  value: openMistakes.when(
                    data: (v) => v.toString(),
                    loading: () => '…',
                    error: (_, __) => '-',
                  ),
                  onTap: () => context.push(AppRoutes.mistakes),
                ),
                _StatCard(
                  icon: Icons.fact_check_outlined,
                  title: 'دقة الامتحانات',
                  value: examAccuracy == null
                      ? '—'
                      : (examAccuracy * 100).round().toString() + '%',
                  onTap: () => context.push(AppRoutes.exams),
                ),
                _StatCard(
                  icon: Icons.pending_actions,
                  title: 'مهام غير مكتملة',
                  value: pending.when(
                    data: (v) => '$v',
                    loading: () => '…',
                    error: (_, __) => '-',
                  ),
                  onTap: () => context.go(AppRoutes.tasks),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          child: Icon(Icons.psychology_outlined),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'اقتراحك الدراسي الآن',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (recommendations.isEmpty)
                      const Text(
                        'لا توجد توصية جديدة الآن. أكمل الدراسة وسجّل نتائجك لتصبح الخطة أدق.',
                      )
                    else
                      ...recommendations
                          .take(3)
                          .map(
                            (item) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                radius: 16,
                                child: Text('${item.priority}'),
                              ),
                              title: Text(item.title),
                              subtitle: Text(item.reason),
                              onTap: () {
                                if (item.action == 'مراجعة متباعدة') {
                                  context.push(AppRoutes.reviews);
                                  return;
                                }
                                if (item.action == 'إعادة حل الأخطاء') {
                                  context.push(AppRoutes.mistakes);
                                  return;
                                }
                                context.push(
                                  AppRoutes.questions +
                                      '?subjectId=' +
                                      item.subjectId.toString(),
                                );
                              },
                            ),
                          ),
                    const SizedBox(height: 4),
                    overdue.when(
                      data: (value) => value > 0
                          ? Text(
                              'تنبيه: لديك $value مهمة متأخرة.',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : const Text('لا توجد مهام متأخرة.'),
                      loading: () => const LinearProgressIndicator(),
                      error: (_, __) => const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              icon: Icons.auto_awesome,
              title: 'الذكاء الاصطناعي المحلي',
              text: 'النموذج المحلي يدعم التلخيص وتوليد الأسئلة والبطاقات وشرح الأخطاء بدون الاعتماد على الإنترنت بعد تحميل ملف GGUF.',
              onTap: () => context.push(AppRoutes.ai),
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
                      onPressed: () => context.push(AppRoutes.smartStudy),
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('خطة ذكية'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => context.push(AppRoutes.smartExam),
                      icon: const Icon(Icons.auto_awesome_motion),
                      label: const Text('امتحان ذكي'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => context.push(AppRoutes.smartTutor),
                      icon: const Icon(Icons.school_outlined),
                      label: const Text('المعلّم الذكي'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => context.push(AppRoutes.reviews),
                      icon: const Icon(Icons.refresh),
                      label: const Text('المراجعة'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => context.push(AppRoutes.exams),
                      icon: const Icon(Icons.assignment_outlined),
                      label: const Text('محاكاة امتحان'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => context.push(AppRoutes.statistics),
                      icon: const Icon(Icons.bar_chart),
                      label: const Text('الإحصائيات'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => context.push(AppRoutes.gpa),
                      icon: const Icon(Icons.calculate_outlined),
                      label: const Text('حاسبة المعدل'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => context.push(AppRoutes.goals),
                      icon: const Icon(Icons.flag_outlined),
                      label: const Text('الأهداف'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => context.push(AppRoutes.gamification),
                      icon: const Icon(Icons.workspace_premium_outlined),
                      label: const Text('الإنجازات'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => context.push(AppRoutes.calendar),
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: const Text('التقويم'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            tasks.when(
              data: (value) => _SectionCard(
                icon: Icons.pending_actions,
                title: 'المهام الحالية',
                text: 'لديك حاليًا $value مهمة في قاعدة البيانات.',
                onTap: () => context.go(AppRoutes.tasks),
              ),
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => const Text('تعذر تحميل المهام'),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.streak});
  final int streak;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                Icons.school,
                size: 30,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'أهلًا بك 👋',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    streak > 0
                        ? '🔥 مستمر منذ $streak أيام — لا تكسر السلسلة اليوم.'
                        : 'ابدأ أول جلسة اليوم وابنِ سلسلة دراسية جديدة.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final VoidCallback? onTap;

  const _StatCard({
    required this.icon,
    required this.title,
    required this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(title),
          ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  final VoidCallback? onTap;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.text,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.all(12),
        leading: CircleAvatar(child: Icon(icon)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(text),
        ),
      ),
    );
  }
}


class _QuickPulse extends StatelessWidget {
  const _QuickPulse({
    required this.todayMinutes,
    required this.dueCards,
    required this.openMistakes,
    required this.onStudy,
    required this.onReview,
    required this.onTutor,
  });

  final int todayMinutes;
  final AsyncValue<int> dueCards;
  final AsyncValue<int> openMistakes;
  final VoidCallback onStudy;
  final VoidCallback onReview;
  final VoidCallback onTutor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cards = dueCards.value ?? 0;
    final mistakes = openMistakes.value ?? 0;

    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.bolt_rounded, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'نبض يومك الدراسي',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '$todayMinutes د',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              cards == 0 && mistakes == 0
                  ? 'ممتاز. لا توجد مراجعات متراكمة.'
                  : 'لديك $cards بطاقات و$mistakes أخطاء تحتاج انتباهك.',
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onStudy,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('ابدأ جلسة'),
                ),
                FilledButton.tonalIcon(
                  onPressed: onReview,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('راجع الآن'),
                ),
                FilledButton.tonalIcon(
                  onPressed: onTutor,
                  icon: const Icon(Icons.psychology_rounded),
                  label: const Text('اسأل المعلّم'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
