import '../../database/app_database.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/widgets/empty_state.dart';
import '../../core/ui/widgets/error_state.dart';
import '../../core/ui/widgets/loading_state.dart';
import '../../database/database_provider.dart';
import '../tasks/application/tasks_use_case.dart';

final tasksProvider = StreamProvider<List<Task>>((ref) {
  return ref.watch(tasksRepositoryProvider).watchAll();
});

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  Future<void> _addTask(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();

    final title = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('إضافة مهمة'),
          content: TextField(
            controller: controller,
            autofocus: true,
            textDirection: TextDirection.rtl,
            decoration: const InputDecoration(
              labelText: 'المهمة',
              hintText: 'مثال: حل تمارين الرياضيات',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.isNotEmpty) Navigator.pop(context, value);
              },
              child: const Text('إضافة'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (title == null || title.isEmpty) return;

    await ref.read(tasksUseCaseProvider).addTask(title: title);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('المهام')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addTask(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('مهمة جديدة'),
      ),
      body: tasks.when(
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              title: 'لا توجد مهام',
              subtitle: 'أضف أول مهمة للدراسة لتبدأ يومك بشكل منظم.',
              icon: Icons.task_alt_outlined,
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final task = items[index];

              return Card(
                child: ListTile(
                  leading: Icon(
                    task.completed
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: task.completed
                        ? Colors.green
                        : Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(
                    task.title,
                    style: TextStyle(
                      decoration: task.completed
                          ? TextDecoration.lineThrough
                          : null,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text('مدة تقديرية: ${task.estimatedMinutes} دقيقة'),
                  onTap: task.completed
                      ? null
                      : () async {
                          await ref
                              .read(tasksUseCaseProvider)
                              .completeTask(task.id);
                        },
                ),
              );
            },
          );
        },
        loading: () => const LoadingState(message: 'جاري تحميل المهام...'),
        error: (error, stackTrace) => ErrorState(
          message: 'حدث خطأ: $error',
          onRetry: () => ref.invalidate(tasksProvider),
        ),
      ),
    );
  }
}
