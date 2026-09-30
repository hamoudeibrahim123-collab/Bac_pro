import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../database/app_database.dart';
import '../../database/database_repositories.dart';
import '../../core/services/branch_scoped_repositories.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});
  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime selected = DateTime.now();
  bool same(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(branchTasksProvider).value ?? const <Task>[];
    final day = tasks
        .where((t) => t.dueDate != null && same(t.dueDate!, selected))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('التقويم الدراسي')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.calendar_today),
              title: Text(
                'المحدد: ' +
                    selected.day.toString() +
                    '/' +
                    selected.month.toString() +
                    '/' +
                    selected.year.toString(),
              ),
              trailing: FilledButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                    initialDate: selected,
                  );
                  if (d != null) setState(() => selected = d);
                },
                child: const Text('اختيار'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (day.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('لا توجد مهام مجدولة لهذا اليوم.'),
              ),
            ),
          ...day.map(
            (t) => Card(
              child: ListTile(
                onTap: () => context.push('/tasks'),
                trailing: const Icon(Icons.chevron_left),
                leading: Icon(
                  t.completed ? Icons.check_circle : Icons.event_note,
                ),
                title: Text(t.title),
                subtitle: Text(
                  'أولوية ' +
                      t.priority.toString() +
                      ' • ' +
                      t.estimatedMinutes.toString() +
                      ' دقيقة',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
