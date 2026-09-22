import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_repositories.dart';

class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions =
        ref.watch(studySessionsProvider).value ?? const <StudySession>[];
    final tasks = ref.watch(tasksProvider).value ?? const <Task>[];
    final focus = sessions.where((s) => s.isFocusSession).toList();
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
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _Stat('اليوم', '${today}د')),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _Stat('الجلسات', '${focus.length}')),
              const SizedBox(width: 8),
              Expanded(child: _Stat('المهام المكتملة', '${completed}')),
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
  const _Stat(this.title, this.value);
  @override
  Widget build(BuildContext context) => Card(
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
  );
}
