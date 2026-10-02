import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_router.dart';
import '../../core/services/study_intelligence/student_learning_report.dart';
import '../../core/services/branch_scoped_repositories.dart';

class LearningReportScreen extends ConsumerWidget {
  const LearningReportScreen({super.key});

  Future<StudentLearningReport> _load(WidgetRef ref) async {
    final lessons = await ref.read(branchLessonsProvider.future);
    final mistakes = await ref.read(branchMistakesProvider.future);
    final attempts = await ref.read(branchExamAttemptsProvider.future);
    return const StudentLearningReportService().build(
      lessons: lessons,
      mistakes: mistakes,
      attempts: attempts,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('تقرير التعلم')),
      body: FutureBuilder<StudentLearningReport>(
        future: _load(ref),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('تعذر بناء التقرير: ${snapshot.error}'));
          }
          final report = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.headline,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text('هذا التقرير مبني على بيانات التعلم المحلية الفعلية، وليس على تقدير أو تخمين.'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MetricChip(label: 'الدروس', value: report.lessonCount),
                  _MetricChip(label: 'متقنة', value: report.masteredLessons),
                  _MetricChip(label: 'ضعيفة', value: report.weakLessons),
                  _MetricChip(label: 'أخطاء مفتوحة', value: report.openMistakes),
                  _MetricChip(label: 'امتحانات', value: report.examAttempts),
                  _MetricChip(label: 'دقة الامتحانات', value: report.examAccuracy, suffix: '%'),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'الخطوة التالية',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ...report.actions.map(
                (action) => Card(
                  child: ListTile(
                    leading: Icon(_actionIcon(action)),
                    title: Text(action),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () {
                      final route = _actionRoute(action);
                      if (route != null) context.push(route);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => context.push(AppRoutes.reviews),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('ابدأ المراجعة'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => context.push(AppRoutes.statistics),
                icon: const Icon(Icons.insights_outlined),
                label: const Text('افتح الإحصاءات'),
              ),
            ],
          );
        },
      ),
    );
  }
}

IconData _actionIcon(String action) {
  if (action.contains('الأخطاء')) return Icons.rule_rounded;
  if (action.contains('درس ضعيف')) return Icons.menu_book_rounded;
  if (action.contains('الاختبار')) return Icons.quiz_rounded;
  return Icons.auto_awesome_rounded;
}

String? _actionRoute(String action) {
  if (action.contains('الأخطاء')) return AppRoutes.reviews;
  if (action.contains('درس ضعيف')) return AppRoutes.smartTutor;
  if (action.contains('الاختبار')) return AppRoutes.smartExam;
  return AppRoutes.reviews;
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
    required this.label,
    required this.value,
    this.suffix = '',
  });

  final String label;
  final int value;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return Chip(label: Text('$label: $value$suffix'));
  }
}
