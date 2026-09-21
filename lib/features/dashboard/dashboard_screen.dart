import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_repositories.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjects = ref.watch(subjectsCountProvider);
    final lessons = ref.watch(lessonsCountProvider);
    final tasks = ref.watch(tasksCountProvider);
    final completed = ref.watch(completedTasksCountProvider);
    final minutes = ref.watch(totalStudyMinutesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('باك — نظام الدراسة الذكي'),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_none),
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
            _WelcomeCard(),
            const SizedBox(height: 16),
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
                ),
                _StatCard(
                  icon: Icons.auto_stories,
                  title: 'الدروس',
                  value: lessons.when(
                    data: (v) => '$v',
                    loading: () => '…',
                    error: (_, __) => '-',
                  ),
                ),
                _StatCard(
                  icon: Icons.task_alt,
                  title: 'المهام المكتملة',
                  value: completed.when(
                    data: (v) => '$v',
                    loading: () => '…',
                    error: (_, __) => '-',
                  ),
                ),
                _StatCard(
                  icon: Icons.schedule,
                  title: 'وقت الدراسة',
                  value: minutes.when(
                    data: (v) => '${v ~/ 60}س ${v % 60}د',
                    loading: () => '…',
                    error: (_, __) => '-',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _SectionCard(
              icon: Icons.psychology_outlined,
              title: 'الذكاء الدراسي',
              text: 'سيحلل التطبيق تقدمك وأخطاءك ومراجعاتك ووقت الدراسة ليبني لك خطة شخصية.',
            ),
            const SizedBox(height: 12),
            _SectionCard(
              icon: Icons.auto_awesome,
              title: 'الذكاء الاصطناعي المحلي',
              text: 'سيتم دمج نموذج محلي لتلخيص الدروس وتوليد الأسئلة والبطاقات وشرح الأخطاء بدون الاعتماد على الإنترنت.',
            ),
            const SizedBox(height: 12),
            tasks.when(
              data: (value) => _SectionCard(
                icon: Icons.pending_actions,
                title: 'المهام الحالية',
                text: 'لديك حاليًا $value مهمة في قاعدة البيانات.',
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
                    'خلينا نبني يوم دراسي منتظم وذكي.',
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

  const _StatCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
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
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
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
