import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_router.dart';
import '../../core/services/branch_scoped_repositories.dart';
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
