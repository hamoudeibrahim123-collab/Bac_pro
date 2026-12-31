import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_router.dart';
import '../../core/services/branch_scoped_repositories.dart';
import '../../core/services/lesson_prerequisite_store.dart';
import '../../core/services/student_branch_context.dart';
import '../../database/app_database.dart';

class LessonFocusScreen extends ConsumerWidget {
  const LessonFocusScreen({required this.lessonId, super.key});
  final int lessonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lessons = ref.watch(branchLessonsProvider);
    final subjects = ref.watch(branchSubjectsProvider);
    final mistakes = ref.watch(branchMistakesProvider);
    final tasks = ref.watch(branchTasksProvider);
    final prerequisites = ref.watch(lessonPrerequisitesProvider);
    final branch = ref.watch(studentBranchProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('تركيز على الدرس')),
      body: lessons.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('تعذر تحميل الدرس: $error')),
        data: (items) {
          Lesson? lesson;
          for (final item in items) {
            if (item.id == lessonId) { lesson = item; break; }
          }
          if (lesson == null) {
            return const Center(child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('هذا الدرس غير متاح ضمن فرعك الحالي أو تم حذفه.'),
            ));
          }
          final currentLesson = lesson!;
          Subject? subject;
          for (final item in subjects.value ?? const <Subject>[]) {
            if (item.id == currentLesson.subjectId) { subject = item; break; }
          }
          final lessonMistakes = (mistakes.value ?? const <Mistake>[])
              .where((item) => item.lessonId == currentLesson.id).toList(growable: false);
          final openTasks = (tasks.value ?? const <Task>[])
              .where((item) => !item.completed && item.lessonId == currentLesson.id)
              .toList(growable: false);
          final mastery = currentLesson.mastery.clamp(0, 100);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(currentLesson.title, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 6),
                  Text(subject?.name ?? 'المادة'),
                  if ((currentLesson.description ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 12), Text(currentLesson.description!),
                  ],
                  const SizedBox(height: 18),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [const Text('مستوى الإتقان'), Text('$mastery%')]),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: mastery / 100),
                  const SizedBox(height: 8),
                  Text('الهدف ${subject?.targetMastery ?? 80}% • ${currentLesson.estimatedMinutes} دقيقة تقديرية'),
                ]),
              )),
              const SizedBox(height: 12),
              _PrerequisiteEditor(
                lesson: currentLesson,
                lessons: items,
                relationships: prerequisites.value ?? const <int, List<int>>{},
                loading: prerequisites.isLoading,
                onChanged: (prerequisiteId, enabled) async {
                  try {
                    await ref.read(lessonPrerequisiteStoreProvider).setPrerequisite(
                      branch: branch,
                      lessonId: currentLesson.id,
                      prerequisiteId: prerequisiteId,
                      enabled: enabled,
                    );
                    ref.invalidate(lessonPrerequisitesProvider);
                  } catch (error) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تعذر حفظ المتطلبات: $error')),
                      );
                    }
                  }
                },
              ),
              const SizedBox(height: 12),
              Card(child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.error_outline_rounded),
                  title: const Text('أخطاء هذا الدرس'),
                  subtitle: Text('${lessonMistakes.length} أخطاء مسجلة'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(AppRoutes.mistakes),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.task_alt_rounded),
                  title: const Text('المهام المرتبطة'),
                  subtitle: Text('${openTasks.length} مهام غير مكتملة'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(AppRoutes.tasks),
                ),
              ])),
              const SizedBox(height: 12),
              Text('خطوتك التالية', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => context.push(AppRoutes.questions),
                icon: const Icon(Icons.quiz_outlined), label: const Text('تدرّب على أسئلة'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.push(AppRoutes.reviews),
                icon: const Icon(Icons.replay_rounded), label: const Text('افتح المراجعة المتباعدة'),
              ),
              if (lessonMistakes.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => context.push(AppRoutes.mistakes),
                  icon: const Icon(Icons.healing_outlined), label: const Text('عالج أخطاء هذا الدرس'),
                ),
            ],
          );
        },
      ),
    );
  }
}


class _PrerequisiteEditor extends StatelessWidget {
  const _PrerequisiteEditor({required this.lesson, required this.lessons, required this.relationships, required this.loading, required this.onChanged});
  final Lesson lesson;
  final List<Lesson> lessons;
  final Map<int, List<int>> relationships;
  final bool loading;
  final void Function(int prerequisiteId, bool enabled) onChanged;

  @override
  Widget build(BuildContext context) {
    final candidates = lessons.where((item) => item.subjectId == lesson.subjectId && item.id != lesson.id).toList(growable: false);
    final selected = (relationships[lesson.id] ?? const <int>[]).toSet();
    return Card(child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const ListTile(leading: Icon(Icons.account_tree_outlined), title: Text('المتطلبات السابقة'), subtitle: Text('حدّد الدروس التي ينبغي إتقانها قبل هذا الدرس. تُحفظ الاختيارات لهذا الفرع.')),
      if (loading) const LinearProgressIndicator()
      else if (candidates.isEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 12), child: Text('أضف دروساً أخرى للمادة حتى تتمكن من ربط المتطلبات.'))
      else ...candidates.map((candidate) => CheckboxListTile(
        dense: true,
        value: selected.contains(candidate.id),
        title: Text(candidate.title),
        subtitle: Text('الإتقان الحالي: ${candidate.mastery}%'),
        onChanged: loading
            ? null
            : (checked) => onChanged(candidate.id, checked == true),
      )),
      if (selected.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Text('عدد المتطلبات المحددة: ${selected.length}')),
    ])));
  }
}
