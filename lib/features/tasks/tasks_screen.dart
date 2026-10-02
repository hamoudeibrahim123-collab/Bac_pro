import '../../database/app_database.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/branch_scoped_repositories.dart';
import '../../core/ui/widgets/empty_state.dart';
import '../../core/ui/widgets/error_state.dart';
import '../../core/ui/widgets/loading_state.dart';
import '../../database/database_provider.dart';
import '../tasks/application/tasks_use_case.dart';

final tasksProvider = branchTasksProvider;

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  Future<void> _addTask(BuildContext context, WidgetRef ref) async {
    final titleController = TextEditingController();
    final minutesController = TextEditingController(text: '30');
    DateTime? dueDate = DateTime.now();
    int priority = 2;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('إضافة مهمة'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                autofocus: true,
                textDirection: TextDirection.rtl,
                decoration: const InputDecoration(labelText: 'المهمة'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: minutesController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'المدة التقديرية بالدقائق',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: priority,
                decoration: const InputDecoration(labelText: 'الأولوية'),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('عالية')),
                  DropdownMenuItem(value: 2, child: Text('متوسطة')),
                  DropdownMenuItem(value: 3, child: Text('منخفضة')),
                ],
                onChanged: (v) {
                  if (v != null) setLocal(() => priority = v);
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('موعد المهمة'),
                subtitle: Text(
                  dueDate == null
                      ? 'بدون موعد'
                      : dueDate!.day.toString() +
                            '/' +
                            dueDate!.month.toString() +
                            '/' +
                            dueDate!.year.toString(),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.calendar_today_outlined),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                      initialDate: dueDate ?? DateTime.now(),
                    );
                    if (picked != null) setLocal(() => dueDate = picked);
                  },
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
    final title = titleController.text.trim();
    final minutes = int.tryParse(minutesController.text) ?? 30;
    titleController.dispose();
    minutesController.dispose();
    if (result != true || title.isEmpty) return;
    try {
      await ref
          .read(tasksUseCaseProvider)
          .addTask(
            title: title,
            dueDate: dueDate,
            priority: priority,
            estimatedMinutes: minutes.clamp(5, 600).toInt(),
          );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر إضافة المهمة: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(branchTasksProvider);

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
                          try {
                            await ref
                                .read(tasksUseCaseProvider)
                                .completeTask(task.id);
                          } catch (error) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('تعذر إكمال المهمة: $error'),
                                ),
                              );
                            }
                          }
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
