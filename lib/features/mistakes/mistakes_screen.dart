import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_repositories.dart';
import 'mistakes_repository.dart';

class MistakesScreen extends ConsumerWidget {
  const MistakesScreen({super.key});

  String _subjectName(int? id, List<Subject> subjects) {
    if (id == null) return 'بدون مادة';
    final match = subjects.where((s) => s.id == id);
    return match.isEmpty ? 'مادة محذوفة' : match.first.name;
  }

  String _lessonName(int? id, List<Lesson> lessons) {
    if (id == null) return '';
    final match = lessons.where((l) => l.id == id);
    return match.isEmpty ? '' : match.first.title;
  }

  bool _isDue(Mistake mistake) {
    final next = mistake.nextReviewAt;
    return next == null || !next.isAfter(DateTime.now());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(mistakesProvider);
    final subjects = ref.watch(subjectsProvider).value ?? const <Subject>[];
    final lessons = ref.watch(lessonsProvider).value ?? const <Lesson>[];
    final due = ref.watch(dueMistakesProvider).value?.length ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('دفتر الأخطاء'),
        actions: [
          if (due > 0)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Center(
                child: Chip(label: Text('للمراجعة ' + due.toString())),
              ),
            ),
        ],
      ),
      body: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            Center(child: Text('تعذر تحميل الأخطاء: ' + e.toString())),
        data: (list) {
          if (list.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle_outline, size: 58),
                    SizedBox(height: 12),
                    Text(
                      'دفتر الأخطاء فارغ',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'حل الأسئلة وسجّل الأخطاء حتى يبني التطبيق مراجعة مخصصة لنقاط ضعفك.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final sorted = [...list]
            ..sort((a, b) {
              final ad = _isDue(a);
              final bd = _isDue(b);
              if (ad != bd) return ad ? -1 : 1;
              return (a.nextReviewAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                  .compareTo(
                    b.nextReviewAt ?? DateTime.fromMillisecondsSinceEpoch(0),
                  );
            });

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            itemCount: sorted.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final mistake = sorted[index];
              final subject = _subjectName(mistake.subjectId, subjects);
              final lesson = _lessonName(mistake.lessonId, lessons);
              final dueNow = _isDue(mistake);

              return Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _review(context, ref, mistake, subject, lesson),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              dueNow
                                  ? Icons.priority_high_rounded
                                  : Icons.history,
                              color: dueNow
                                  ? Theme.of(context).colorScheme.error
                                  : null,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                subject,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Chip(label: Text(mistake.mastery.toString() + '%')),
                          ],
                        ),
                        if (lesson.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            lesson,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 8),
                        if (mistake.note?.trim().isNotEmpty == true)
                          Text(
                            mistake.note!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Text('التكرار: ' + mistake.repetitions.toString()),
                            const Spacer(),
                            Text(
                              dueNow
                                  ? 'حان وقت المراجعة'
                                  : 'المراجعة القادمة ' +
                                        _dateLabel(mistake.nextReviewAt!),
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: dueNow
                                    ? Theme.of(context).colorScheme.error
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _dateLabel(DateTime date) {
    final now = DateTime.now();
    final days = date.difference(now).inDays;
    if (days <= 0) return 'اليوم';
    if (days == 1) return 'غداً';
    return 'بعد ' + days.toString() + ' أيام';
  }

  Future<void> _review(
    BuildContext context,
    WidgetRef ref,
    Mistake mistake,
    String subject,
    String lesson,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(subject, style: Theme.of(context).textTheme.titleMedium),
              if (lesson.isNotEmpty) Text(lesson),
              const SizedBox(height: 12),
              Text(
                mistake.note?.trim().isNotEmpty == true
                    ? mistake.note!
                    : 'راجع سبب الخطأ وحاول حل السؤال مرة أخرى.',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () async {
                  await ref
                      .read(mistakesActionsProvider)
                      .resolve(mistake, understood: true);
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                },
                icon: const Icon(Icons.check),
                label: const Text('فهمت الخطأ'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  await ref
                      .read(mistakesActionsProvider)
                      .resolve(mistake, understood: false);
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                },
                icon: const Icon(Icons.refresh),
                label: const Text('ما زلت أخطئ — أعد المراجعة قريباً'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
