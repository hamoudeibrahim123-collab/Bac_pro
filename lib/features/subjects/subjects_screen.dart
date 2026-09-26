import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/widgets/empty_state.dart';
import '../../core/ui/widgets/error_state.dart';
import '../../core/ui/widgets/loading_state.dart';
import '../../core/router/app_router.dart';
import '../../database/app_database.dart';
import '../../database/database_repositories.dart';
import 'application/subjects_use_case.dart';

final subjectsProvider = StreamProvider<List<Subject>>((ref) {
  return ref.watch(subjectsRepositoryProvider).watchAll();
});

class SubjectsScreen extends ConsumerWidget {
  const SubjectsScreen({super.key});

  Future<void> _addSubject(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    var coefficient = 1;
    var target = 80;
    final result = await showDialog<_SubjectFormResult>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('إضافة مادة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  textDirection: TextDirection.rtl,
                  decoration: const InputDecoration(
                    labelText: 'اسم المادة',
                    hintText: 'مثال: الرياضيات',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: coefficient,
                  decoration: const InputDecoration(labelText: 'المعامل'),
                  items: [
                    for (var i = 1; i <= 10; i++)
                      DropdownMenuItem(value: i, child: Text('$i')),
                  ],
                  onChanged: (v) => setState(() => coefficient = v ?? 1),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: target,
                  decoration: const InputDecoration(labelText: 'هدف الإتقان'),
                  items: [
                    for (final v in [50, 60, 70, 80, 90, 100])
                      DropdownMenuItem(value: v, child: Text('$v%')),
                  ],
                  onChanged: (v) => setState(() => target = v ?? 80),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                final name = controller.text.trim();
                if (name.isNotEmpty)
                  Navigator.pop(
                    context,
                    _SubjectFormResult(
                      name: name,
                      coefficient: coefficient,
                      targetMastery: target,
                    ),
                  );
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
    final name = controller.text.trim();
    controller.dispose();
    if (result == null || name.isEmpty || !context.mounted) return;
    final id = await ref
        .read(subjectsUseCaseProvider)
        .addSubject(
          name: name,
          coefficient: result.coefficient,
          targetMastery: result.targetMastery,
        );
    if (!context.mounted) return;
    context.push(AppRoutes.subject(id));
  }

  int _masteryFor(Subject subject, List<Lesson> lessons) {
    final items = lessons.where((l) => l.subjectId == subject.id).toList();
    if (items.isEmpty) return 0;
    return (items.fold<int>(0, (sum, l) => sum + l.mastery) / items.length)
        .round()
        .clamp(0, 100);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjects = ref.watch(subjectsProvider);
    final lessons = ref.watch(lessonsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('المواد')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addSubject(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('مادة جديدة'),
      ),
      body: subjects.when(
        data: (items) {
          if (items.isEmpty)
            return const EmptyState(
              title: 'لا توجد مواد بعد',
              subtitle: 'أضف أول مادة للبدء في خطتك الدراسية.',
              icon: Icons.book_outlined,
            );
          final lessonItems = lessons.value ?? const <Lesson>[];
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final subject = items[index];
              final mastery = _masteryFor(subject, lessonItems);
              final count = lessonItems
                  .where((l) => l.subjectId == subject.id)
                  .length;
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.push(AppRoutes.subject(subject.id)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 25,
                          child: Text(
                            subject.name.isEmpty
                                ? '?'
                                : subject.name.characters.first,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                subject.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$count دروس • الهدف ${subject.targetMastery}% • المعامل ${subject.coefficient}',
                              ),
                              const SizedBox(height: 10),
                              LinearProgressIndicator(
                                value: mastery / 100,
                                minHeight: 7,
                              ),
                              const SizedBox(height: 5),
                              Text('الإتقان $mastery%'),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.chevron_left),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
        loading: () => const LoadingState(message: 'جاري تحميل المواد...'),
        error: (error, _) => ErrorState(
          message: 'حدث خطأ: $error',
          onRetry: () => ref.invalidate(subjectsProvider),
        ),
      ),
    );
  }
}

class _SubjectFormResult {
  const _SubjectFormResult({
    required this.name,
    required this.coefficient,
    required this.targetMastery,
  });
  final String name;
  final int coefficient;
  final int targetMastery;
}
