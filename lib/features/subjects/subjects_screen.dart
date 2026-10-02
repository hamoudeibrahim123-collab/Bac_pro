import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/router/app_router.dart';
import '../../core/services/branch_scoped_repositories.dart';
import '../../core/services/student_branch_context.dart';
import '../../core/ui/widgets/empty_state.dart';
import '../../core/ui/widgets/error_state.dart';
import '../../core/ui/widgets/loading_state.dart';
import '../../core/widgets/bac_pro_brand_mark.dart';
import '../subjects/application/subjects_use_case.dart';
import '../../database/app_database.dart';

final subjectAssessmentScoreProvider =
    FutureProvider.family<int?, int>((ref, subjectId) async {
  final prefs = await SharedPreferences.getInstance();
  final branch = prefs.getString('onboarding_branch');
  if (branch == null) return null;
  return prefs.getInt(branchScopedSubjectScoreKey(branch, subjectId));
});

class SubjectsScreen extends ConsumerWidget {
  const SubjectsScreen({super.key});

  Future<void> _addSubject(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إضافة مادة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textDirection: TextDirection.rtl,
          decoration: const InputDecoration(
            labelText: 'اسم المادة',
            hintText: 'مثال: الرياضيات',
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
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    try {
      await ref.read(subjectsUseCaseProvider).addSubject(name: name);
      ref.invalidate(branchSubjectsProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر إضافة المادة: $error')),
        );
      }
    }
  }

  int _masteryFor(Subject subject, List<Lesson> lessons) {
    final subjectLessons =
        lessons.where((l) => l.subjectId == subject.id).toList();
    if (subjectLessons.isEmpty) return 0;
    final total = subjectLessons.fold<int>(
      0,
      (sum, lesson) => sum + lesson.mastery,
    );
    return (total / subjectLessons.length).round().clamp(0, 100);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjects = ref.watch(branchSubjectsProvider);
    final lessons = ref.watch(branchLessonsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('المواد')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addSubject(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('مادة جديدة'),
      ),
      body: subjects.when(
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              title: 'لا توجد مواد لهذا الفرع',
              subtitle: 'أضف مادة أو حمّل بنك مواد الفرع للبدء.',
              icon: Icons.book_outlined,
            );
          }
          final lessonItems = lessons.value ?? const <Lesson>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              _SubjectsHero(count: items.length),
              const SizedBox(height: 14),
              ...List.generate(items.length, (index) {
                final subject = items[index];
                final mastery = _masteryFor(subject, lessonItems);
                final levelScore =
                    ref.watch(subjectAssessmentScoreProvider(subject.id)).value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: CircleAvatar(
                        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                        foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
                        child: Text(
                          subject.name.isEmpty ? '?' : subject.name.characters.first,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      title: Text(
                        subject.name,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          levelScore == null
                              ? 'اختبار المستوى: لم يُجرَ بعد • الإتقان $mastery% • الهدف ${subject.targetMastery}% • المعامل ${subject.coefficient}'
                              : 'مستوى الاختبار: $levelScore/100 • الإتقان $mastery% • الهدف ${subject.targetMastery}% • المعامل ${subject.coefficient}',
                        ),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.speed_rounded),
                        tooltip: 'اختبار مستوى المادة',
                        onPressed: () => context.push(AppRoutes.subjectAssessment),
                      ),
                    ),
                  ),
                );
              }),
            ],
          );
        },
        loading: () => const LoadingState(message: 'جاري تحميل المواد...'),
        error: (error, stackTrace) => ErrorState(
          message: 'حدث خطأ: $error',
          onRetry: () => ref.invalidate(branchSubjectsProvider),
        ),
      ),
    );
  }
}

class _SubjectsHero extends StatelessWidget {
  const _SubjectsHero({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [scheme.primary, const Color(0xFF145277)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          const BacProBrandMark(size: 58),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'موادك الدراسية',
                  style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  '$count مواد في الفرع الحالي',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
