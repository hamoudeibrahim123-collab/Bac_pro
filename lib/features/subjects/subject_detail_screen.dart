import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../database/app_database.dart';
import '../../database/database_provider.dart';
import '../../core/router/app_router.dart';
import 'application/subjects_use_case.dart';
import 'data/subjects_repository.dart';

final subjectByIdProvider = StreamProvider.family.autoDispose<Subject, int>(
  (ref, id) => ref.watch(subjectsRepositoryProvider).watchById(id),
);

final subjectLessonsProvider = StreamProvider.family
    .autoDispose<List<Lesson>, int>(
      (ref, id) => ref.watch(subjectsRepositoryProvider).watchLessons(id),
    );

class SubjectDetailScreen extends ConsumerWidget {
  const SubjectDetailScreen({super.key, required this.subjectId});
  final int subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subject = ref.watch(subjectByIdProvider(subjectId));
    final lessons = ref.watch(subjectLessonsProvider(subjectId));

    return Scaffold(
      appBar: AppBar(
        title: subject.when(
          data: (s) => Text(s.name),
          loading: () => const Text('المادة'),
          error: (_, __) => const Text('المادة'),
        ),
        actions: [
          subject.maybeWhen(
            data: (s) => IconButton(
              tooltip: 'تعديل المادة',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _editSubject(context, ref, s),
            ),
            orElse: () => null,
          ),
          IconButton(
            tooltip: 'حذف المادة',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _deleteSubject(context, ref),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _lessonDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('إضافة درس'),
      ),
      body: subject.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            Center(child: Text('تعذر تحميل المادة\n' + e.toString())),
        data: (s) => lessons.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) =>
              Center(child: Text('تعذر تحميل الدروس\n' + e.toString())),
          data: (items) {
            final mastery = items.isEmpty
                ? 0
                : (items.fold<int>(0, (sum, l) => sum + l.mastery) /
                          items.length)
                      .round()
                      .clamp(0, 100);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 27,
                              child: Text(
                                s.name.isEmpty ? '?' : s.name.characters.first,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                s.name,
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'الإتقان ' + mastery.toString() + '%',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: mastery / 100,
                          minHeight: 8,
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Chip(
                              label: Text(
                                'الهدف ' + s.targetMastery.toString() + '%',
                              ),
                            ),
                            Chip(
                              label: Text(
                                'المعامل ' + s.coefficient.toString(),
                              ),
                            ),
                            Chip(label: Text(items.length.toString() + ' درس')),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: () => context.push(
                                Uri(
                                  path: AppRoutes.pomodoro,
                                  queryParameters: {
                                    'subjectId': subjectId.toString(),
                                  },
                                ).toString(),
                              ),
                              icon: const Icon(Icons.timer_outlined),
                              label: const Text('ابدأ تركيز'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () => context.push(
                                Uri(
                                  path: AppRoutes.questions,
                                  queryParameters: {
                                    'subjectId': subjectId.toString(),
                                  },
                                ).toString(),
                              ),
                              icon: const Icon(Icons.quiz_outlined),
                              label: const Text('أسئلة المادة'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () => context.push(
                                Uri(
                                  path: AppRoutes.flashcards,
                                  queryParameters: {
                                    'subjectId': subjectId.toString(),
                                  },
                                ).toString(),
                              ),
                              icon: const Icon(Icons.style_outlined),
                              label: const Text('بطاقات المادة'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => context.push(
                                Uri(
                                  path: AppRoutes.tasks,
                                  queryParameters: {
                                    'subjectId': subjectId.toString(),
                                  },
                                ).toString(),
                              ),
                              icon: const Icon(Icons.task_alt_outlined),
                              label: const Text('مهام المادة'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => context.push(
                                Uri(
                                  path: AppRoutes.ai,
                                  queryParameters: {
                                    'subjectId': subjectId.toString(),
                                  },
                                ).toString(),
                              ),
                              icon: const Icon(Icons.auto_awesome_outlined),
                              label: const Text('اسأل الذكاء عن المادة'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'دروس المادة',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                if (items.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        children: [
                          const Icon(Icons.menu_book_outlined, size: 42),
                          const SizedBox(height: 10),
                          const Text(
                            'المادة جاهزة، لكن لا يوجد فيها دروس بعد.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => _lessonDialog(context, ref),
                            icon: const Icon(Icons.add),
                            label: const Text('أضف أول درس'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...items.map(
                    (lesson) => Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _lessonActions(context, ref, lesson),
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Text(lesson.mastery.toString() + '%'),
                          ),
                          title: Text(
                            lesson.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            lesson.estimatedMinutes.toString() +
                                ' دقيقة' +
                                (lesson.description == null
                                    ? ''
                                    : ' • ' + lesson.description!),
                          ),
                          trailing: const Icon(Icons.chevron_left_rounded),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _lessonActions(
    BuildContext context,
    WidgetRef ref,
    Lesson lesson,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(
              lesson.title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (lesson.description?.trim().isNotEmpty == true) ...[
              const SizedBox(height: 8),
              Text(lesson.description!),
            ],
            const SizedBox(height: 12),
            LinearProgressIndicator(value: lesson.mastery / 100),
            const SizedBox(height: 6),
            Text(
              'الإتقان ' +
                  lesson.mastery.toString() +
                  '% • المدة ' +
                  lesson.estimatedMinutes.toString() +
                  ' دقيقة',
            ),
            const SizedBox(height: 14),
            ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: const Text('ابدأ جلسة لهذا الدرس'),
              subtitle: const Text('سيُحفظ وقت التركيز تحت المادة والدرس.'),
              onTap: () {
                Navigator.pop(sheetContext);
                context.push(
                  Uri(
                    path: AppRoutes.pomodoro,
                    queryParameters: {
                      'subjectId': subjectId.toString(),
                      'lessonId': lesson.id.toString(),
                    },
                  ).toString(),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.quiz_outlined),
              title: const Text('تدريب على أسئلة الدرس'),
              onTap: () {
                Navigator.pop(sheetContext);
                context.push(
                  Uri(
                    path: AppRoutes.questions,
                    queryParameters: {
                      'subjectId': subjectId.toString(),
                      'lessonId': lesson.id.toString(),
                    },
                  ).toString(),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.task_alt_outlined),
              title: const Text('أنشئ مهمة لهذا الدرس'),
              onTap: () {
                Navigator.pop(sheetContext);
                context.push(
                  Uri(
                    path: AppRoutes.tasks,
                    queryParameters: {
                      'subjectId': subjectId.toString(),
                      'lessonId': lesson.id.toString(),
                    },
                  ).toString(),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('تعديل الدرس'),
              onTap: () {
                Navigator.pop(sheetContext);
                _lessonDialog(context, ref, lesson: lesson);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('حذف الدرس'),
              onTap: () {
                Navigator.pop(sheetContext);
                _deleteLesson(context, ref, lesson);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteSubject(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف المادة وكل محتوياتها؟'),
        content: const Text(
          'سيتم حذف الدروس والأسئلة والبطاقات والأخطاء والمهام والجلسات والملفات المرتبطة بهذه المادة. هذا الإجراء لا يمكن التراجع عنه.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await ref.read(subjectsUseCaseProvider).deleteSubject(subjectId);
    if (context.mounted) Navigator.pop(context);
  }

  Future<void> _editSubject(
    BuildContext context,
    WidgetRef ref,
    Subject subject,
  ) async {
    final name = TextEditingController(text: subject.name);
    var coefficient = subject.coefficient;
    var target = subject.targetMastery;

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('تعديل المادة'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                textDirection: TextDirection.rtl,
                decoration: const InputDecoration(labelText: 'اسم المادة'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: coefficient,
                decoration: const InputDecoration(labelText: 'المعامل'),
                items: [
                  for (var i = 1; i <= 10; i++)
                    DropdownMenuItem(value: i, child: Text(i.toString())),
                ],
                onChanged: (v) => setState(() => coefficient = v ?? 1),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: target,
                decoration: const InputDecoration(labelText: 'هدف الإتقان'),
                items: [
                  for (final v in [50, 60, 70, 80, 90, 100])
                    DropdownMenuItem(value: v, child: Text(v.toString() + '%')),
                ],
                onChanged: (v) => setState(() => target = v ?? 80),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, name.text.trim().isNotEmpty),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    final value = name.text.trim();
    name.dispose();
    if (ok != true || value.isEmpty || !context.mounted) return;

    await ref
        .read(subjectsUseCaseProvider)
        .updateSubject(
          id: subject.id,
          name: value,
          coefficient: coefficient,
          targetMastery: target,
        );
  }

  Future<void> _lessonDialog(
    BuildContext context,
    WidgetRef ref, {
    Lesson? lesson,
  }) async {
    final title = TextEditingController(text: lesson?.title ?? '');
    final description = TextEditingController(text: lesson?.description ?? '');
    var minutes = lesson?.estimatedMinutes ?? 30;
    var mastery = lesson?.mastery ?? 0;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(lesson == null ? 'إضافة درس' : 'تعديل الدرس'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  autofocus: true,
                  textDirection: TextDirection.rtl,
                  decoration: const InputDecoration(
                    labelText: 'اسم الدرس',
                    hintText: 'مثال: الاشتقاق',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: description,
                  textDirection: TextDirection.rtl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'وصف مختصر'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: minutes,
                  decoration: const InputDecoration(
                    labelText: 'المدة المتوقعة',
                  ),
                  items: [
                    for (final v in [15, 30, 45, 60, 90, 120])
                      DropdownMenuItem(
                        value: v,
                        child: Text(v.toString() + ' دقيقة'),
                      ),
                  ],
                  onChanged: (v) => setState(() => minutes = v ?? 30),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: mastery,
                  decoration: const InputDecoration(
                    labelText: 'مستوى الإتقان الحالي',
                  ),
                  items: [
                    for (final v in [0, 20, 40, 60, 70, 80, 90, 100])
                      DropdownMenuItem(
                        value: v,
                        child: Text(v.toString() + '%'),
                      ),
                  ],
                  onChanged: (v) => setState(() => mastery = v ?? 0),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, title.text.trim().isNotEmpty),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    final titleValue = title.text.trim();
    final descValue = description.text.trim();
    title.dispose();
    description.dispose();
    if (result != true || titleValue.isEmpty || !context.mounted) return;

    final useCase = ref.read(subjectsUseCaseProvider);
    if (lesson == null) {
      await useCase.addLesson(
        subjectId: subjectId,
        title: titleValue,
        description: descValue,
        estimatedMinutes: minutes,
        mastery: mastery,
      );
    } else {
      await useCase.updateLesson(
        id: lesson.id,
        title: titleValue,
        description: descValue,
        estimatedMinutes: minutes,
        mastery: mastery,
      );
    }
  }

  Future<void> _deleteLesson(
    BuildContext context,
    WidgetRef ref,
    Lesson lesson,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الدرس؟'),
        content: Text('سيتم حذف «' + lesson.title + '».'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await ref.read(subjectsUseCaseProvider).deleteLesson(lesson.id);
    }
  }
}
