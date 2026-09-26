import '../../database/app_database.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/widgets/empty_state.dart';
import '../../core/ui/widgets/error_state.dart';
import '../../core/ui/widgets/loading_state.dart';
import '../../core/router/app_router.dart';
import '../../database/database_provider.dart';
import '../../database/database_repositories.dart' as db_repos;
import '../tasks/application/tasks_use_case.dart';

final tasksProvider = StreamProvider<List<Task>>((ref) {
  return ref.watch(tasksRepositoryProvider).watchAll();
});

class TasksScreen extends ConsumerWidget {
  const TasksScreen({
    super.key,
    this.initialDueDate,
    this.initialSubjectId,
    this.initialLessonId,
  });
  final DateTime? initialDueDate;
  final int? initialSubjectId;
  final int? initialLessonId;

  Future<void> _addTask(
    BuildContext context,
    WidgetRef ref, {
    Task? task,
    DateTime? initialDueDate,
  }) async {
    final titleController = TextEditingController(text: task?.title ?? '');
    final descriptionController =
        TextEditingController(text: task?.description ?? '');
    final subjects =
        ref.read(db_repos.subjectsProvider).value ?? const <Subject>[];
    final lessons =
        ref.read(db_repos.lessonsProvider).value ?? const <Lesson>[];

    var subjectId = task?.subjectId ?? this.initialSubjectId;
    var lessonId = task?.lessonId ?? this.initialLessonId;
    DateTime? dueDate = task?.dueDate ?? initialDueDate ?? DateTime.now();
    var priority = task?.priority ?? 2;
    var minutes = task?.estimatedMinutes ?? 30;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) {
          final filteredLessons = subjectId == null
              ? const <Lesson>[]
              : lessons.where((l) => l.subjectId == subjectId).toList();

          return AlertDialog(
            title: Text(task == null ? 'إضافة مهمة' : 'تعديل المهمة'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    autofocus: true,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      labelText: 'المهمة',
                      hintText: 'مثال: حل تمارين الاشتقاق',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descriptionController,
                    maxLines: 2,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      labelText: 'وصف اختياري',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: subjectId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'المادة'),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('بدون مادة'),
                      ),
                      ...subjects.map(
                        (s) => DropdownMenuItem<int?>(
                          value: s.id,
                          child: Text(s.name),
                        ),
                      ),
                    ],
                    onChanged: (value) => setLocal(() {
                      subjectId = value;
                      lessonId = null;
                    }),
                  ),
                  if (subjectId != null) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int?>(
                      initialValue: lessonId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'الدرس'),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('بدون درس محدد'),
                        ),
                        ...filteredLessons.map(
                          (lesson) => DropdownMenuItem<int?>(
                            value: lesson.id,
                            child: Text(lesson.title),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setLocal(() => lessonId = value),
                    ),
                  ],
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: priority,
                    decoration: const InputDecoration(labelText: 'الأولوية'),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('عالية')),
                      DropdownMenuItem(value: 2, child: Text('متوسطة')),
                      DropdownMenuItem(value: 3, child: Text('منخفضة')),
                    ],
                    onChanged: (value) =>
                        setLocal(() => priority = value ?? 2),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: minutes,
                    decoration:
                        const InputDecoration(labelText: 'المدة التقديرية'),
                    items: const [
                      DropdownMenuItem(value: 15, child: Text('15 دقيقة')),
                      DropdownMenuItem(value: 30, child: Text('30 دقيقة')),
                      DropdownMenuItem(value: 45, child: Text('45 دقيقة')),
                      DropdownMenuItem(value: 60, child: Text('60 دقيقة')),
                      DropdownMenuItem(value: 90, child: Text('90 دقيقة')),
                      DropdownMenuItem(value: 120, child: Text('120 دقيقة')),
                    ],
                    onChanged: (value) =>
                        setLocal(() => minutes = value ?? 30),
                  ),
                  const SizedBox(height: 6),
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
                          firstDate: DateTime(2020),
                          lastDate:
                              DateTime.now().add(const Duration(days: 3650)),
                          initialDate: dueDate ?? DateTime.now(),
                        );
                        if (picked != null) {
                          setLocal(() => dueDate = picked);
                        }
                      },
                    ),
                  ),
                  TextButton(
                    onPressed: () => setLocal(() => dueDate = null),
                    child: const Text('إزالة الموعد'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () {
                  if (titleController.text.trim().isEmpty) return;
                  Navigator.pop(dialogContext, true);
                },
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );

    final title = titleController.text.trim();
    final description = descriptionController.text.trim();
    titleController.dispose();
    descriptionController.dispose();

    if (result != true || title.isEmpty || !context.mounted) return;

    try {
      final useCase = ref.read(tasksUseCaseProvider);
      if (task == null) {
        await useCase.addTask(
          title: title,
          description: description.isEmpty ? null : description,
          subjectId: subjectId,
          lessonId: lessonId,
          dueDate: dueDate,
          priority: priority,
          estimatedMinutes: minutes,
        );
      } else {
        await useCase.updateTask(
          id: task.id,
          title: title,
          description: description.isEmpty ? null : description,
          subjectId: subjectId,
          lessonId: lessonId,
          dueDate: dueDate,
          priority: priority,
          estimatedMinutes: minutes,
        );
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(task == null ? 'تمت إضافة المهمة.' : 'تم تحديث المهمة.'),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ المهمة: ' + error.toString())),
        );
      }
    }
  }

  Future<void> _openTaskActions(
    BuildContext context,
    WidgetRef ref,
    Task task,
  ) async {
    final subjects =
        ref.read(db_repos.subjectsProvider).value ?? const <Subject>[];
    final lessons =
        ref.read(db_repos.lessonsProvider).value ?? const <Lesson>[];
    String? subjectName;
    String? lessonName;

    for (final subject in subjects) {
      if (subject.id == task.subjectId) subjectName = subject.name;
    }
    for (final lesson in lessons) {
      if (lesson.id == task.lessonId) lessonName = lesson.title;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(
              task.title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (task.description?.isNotEmpty == true) ...[
              const SizedBox(height: 8),
              Text(task.description!),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (subjectName != null) Chip(label: Text(subjectName)),
                if (lessonName != null) Chip(label: Text(lessonName)),
                Chip(label: Text(task.estimatedMinutes.toString() + ' دقيقة')),
              ],
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: Icon(
                task.completed
                    ? Icons.undo_rounded
                    : Icons.check_circle_outline,
              ),
              title: Text(task.completed ? 'إعادة فتح المهمة' : 'تحديد كمكتملة'),
              subtitle: Text(
                task.completed
                    ? 'إرجاعها إلى المهام النشطة.'
                    : 'سيُحتسب الإنجاز ضمن إحصائياتك.',
              ),
              onTap: () async {
                await ref
                    .read(tasksUseCaseProvider)
                    .setCompleted(task.id, !task.completed);
                if (sheetContext.mounted) Navigator.pop(sheetContext);
              },
            ),
            if (!task.completed && task.subjectId != null)
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: const Text('ابدأ جلسة تركيز'),
                subtitle: const Text('مع المادة المرتبطة بهذه المهمة.'),
                onTap: () {
                  final params = <String, String>{
                    'subjectId': task.subjectId.toString(),
                  };
                  if (task.lessonId != null) {
                    params['lessonId'] = task.lessonId.toString();
                  }
                  Navigator.pop(sheetContext);
                  context.push(
                    Uri(
                      path: AppRoutes.pomodoro,
                      queryParameters: params,
                    ).toString(),
                  );
                },
              ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('تعديل المهمة'),
              onTap: () {
                Navigator.pop(sheetContext);
                _addTask(context, ref, task: task);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('حذف المهمة'),
              onTap: () async {
                await ref.read(tasksUseCaseProvider).deleteTask(task.id);
                if (sheetContext.mounted) Navigator.pop(sheetContext);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          initialDueDate == null
              ? 'المهام'
              : 'مهام ' +
                  initialDueDate!.day.toString() +
                  '/' +
                  initialDueDate!.month.toString(),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addTask(context, ref, initialDueDate: initialDueDate),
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

          final visibleItems = items.where((task) {
            if (initialDueDate != null) {
              final due = task.dueDate;
              if (due == null ||
                  due.year != initialDueDate!.year ||
                  due.month != initialDueDate!.month ||
                  due.day != initialDueDate!.day) {
                return false;
              }
            }
            if (initialSubjectId != null &&
                task.subjectId != initialSubjectId) {
              return false;
            }
            if (initialLessonId != null &&
                task.lessonId != initialLessonId) {
              return false;
            }
            return true;
          }).toList();

          if (visibleItems.isEmpty) {
            return Center(
              child: Text(
                initialDueDate != null
                    ? 'لا توجد مهام في اليوم المحدد.'
                    : initialSubjectId != null
                        ? 'لا توجد مهام للمادة المحددة.'
                        : 'لا توجد مهام.',
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: visibleItems.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final task = visibleItems[index];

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
                  onTap: () => _openTaskActions(context, ref, task),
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
