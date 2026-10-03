import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/services/study_intelligence/adaptive_study_engine.dart';
import '../../core/services/branch_scoped_repositories.dart';
import '../../core/services/study_intelligence/student_learning_report.dart';
import '../../database/app_database.dart';
import '../../database/database_repositories.dart';
import '../mistakes/mistakes_repository.dart';
import '../exams/exam_paper_repository.dart';
import '../../core/widgets/bac_pro_brand_mark.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjects = ref.watch(branchSubjectsProvider).value ?? const [];
    final lessons = ref.watch(branchLessonsProvider).value ?? const [];
    final mistakes = ref.watch(branchMistakesProvider).value ?? const [];
    final sessions = ref.watch(branchStudySessionsProvider).value ?? const [];
    final tasks = ref.watch(branchTasksProvider).value ?? const [];
    final exams = ref.watch(branchExamPapersProvider).value ?? const [];
    final reviews = ref.watch(branchReviewsProvider).value ?? const <Review>[];
    final attempts =
        ref.watch(branchExamAttemptsProvider).value ?? const <ExamAttempt>[];
    final diagnosticScores =
        ref.watch(diagnosticScoresProvider).value ?? const <int, int>{};
    final branchDiagnosticScore = ref
        .watch(branchDiagnosticScoreProvider)
        .value;

    final todayMinutes = ref.watch(branchTodayStudyMinutesProvider);
    final streak = ref.watch(branchStudyStreakProvider);
    final dueCards = ref.watch(branchDueFlashcardsCountProvider);
    final openMistakes = mistakes.where((m) => m.mastery < 80).length;
    final pendingTasks = ref.watch(branchPendingTasksProvider);

    final plan = AdaptiveStudyEngine.build(
      subjects: subjects,
      lessons: lessons,
      mistakes: mistakes,
      sessions: sessions,
      tasks: tasks,
      reviews: reviews,
      exams: exams,
      examAttempts: attempts,
      diagnosticScores: diagnosticScores,
      branchDiagnosticScore: branchDiagnosticScore,
      availableMinutes: 90,
    );

    final readiness = _readiness(
      lessons: lessons,
      mistakes: mistakes,
      reviews: reviews,
      attempts: attempts,
    );
    final learningReport = const StudentLearningReportService().build(
      lessons: lessons,
      mistakes: mistakes,
      attempts: attempts,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('باك'),
        actions: [
          IconButton(
            onPressed: () => context.push(AppRoutes.ai),
            icon: const Icon(Icons.psychology_outlined),
            tooltip: 'الذكاء الاصطناعي',
          ),
          IconButton(
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'الإعدادات',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(branchSubjectsProvider);
          ref.invalidate(branchLessonsProvider);
          ref.invalidate(branchMistakesProvider);
          ref.invalidate(branchStudySessionsProvider);
          ref.invalidate(branchTasksProvider);
          ref.invalidate(branchExamPapersProvider);
          ref.invalidate(branchReviewsProvider);
          ref.invalidate(branchExamAttemptsProvider);
          ref.invalidate(branchFlashcardsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
          children: [
            _HeaderCard(streak: streak, todayMinutes: todayMinutes),
            const SizedBox(height: 14),
            _TodayPlanCard(
              plan: plan,
              onStart: () => context.push(AppRoutes.smartStudy),
            ),
            const SizedBox(height: 14),
            _ReadinessCard(readiness: readiness),
            const SizedBox(height: 14),
            _LearningReportCard(report: learningReport),
            if (exams.any(
              (e) => e.examDate != null && e.examDate!.isAfter(DateTime.now()),
            ))
              _ExamCountdownCard(exams: exams),
            const SizedBox(height: 14),
            _AttentionCard(
              dueCards: dueCards,
              openMistakes: openMistakes,
              pendingTasks: pendingTasks,
              onReview: () => context.push(AppRoutes.reviews),
              onMistakes: () => context.push(AppRoutes.mistakes),
              onTasks: () => context.push(AppRoutes.tasks),
            ),
            const SizedBox(height: 14),
            _ProgressSummary(
              subjects: subjects.length,
              lessons: lessons.length,
              todayMinutes: todayMinutes,
              streak: streak,
            ),
            const SizedBox(height: 14),
            Card(
              child: Column(
                children: [
                  _ActionTile(
                    icon: Icons.auto_awesome,
                    title: 'المعلّم الذكي',
                    subtitle: 'اسأل عن درس، اطلب شرحاً، أو افهم خطأً سابقاً.',
                    onTap: () => context.push(AppRoutes.smartTutor),
                  ),
                  const Divider(height: 1),
                  _ActionTile(
                    icon: Icons.insights_outlined,
                    title: 'اختبار تحديد المستوى',
                    subtitle:
                        'اختبار قصير يحدد نقطة البداية ويغذي الخطة التكيفية.',
                    onTap: () => context.push(AppRoutes.diagnostic),
                  ),
                  const Divider(height: 1),
                  _ActionTile(
                    icon: Icons.speed_rounded,
                    title: 'تحديد مستوى كل مادة',
                    subtitle: 'أسئلة قصيرة لكل مادة ونتيجة من 100 لتعرف نقطة البداية.',
                    onTap: () => context.push(AppRoutes.subjectAssessment),
                  ),
                  const Divider(height: 1),
                  _ActionTile(
                    icon: Icons.assignment_outlined,
                    title: 'محاكاة امتحان',
                    subtitle: 'اختبر نفسك وسجّل نتائجك لتصبح الخطة أذكى.',
                    onTap: () => context.push(AppRoutes.exams),
                  ),
                  const Divider(height: 1),
                  _ActionTile(
                    icon: Icons.bar_chart_rounded,
                    title: 'تحليل تقدّمك',
                    subtitle: 'شاهد الإحصائيات ونقاط القوة والضعف بالتفصيل.',
                    onTap: () => context.push(AppRoutes.statistics),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static int? _readiness({
    required List<Lesson> lessons,
    required List<Mistake> mistakes,
    required List<Review> reviews,
    required List<ExamAttempt> attempts,
  }) {
    if (lessons.isEmpty) return null;

    final mastered = lessons.where((x) => x.mastery >= 80).length;
    final mastery = lessons.isEmpty ? 0.0 : mastered / lessons.length * 100;

    final unresolved = mistakes.where((x) => x.mastery < 80).length;
    final mistakeScore = lessons.isEmpty
        ? 100.0
        : (100 - unresolved / lessons.length * 100).clamp(0, 100).toDouble();

    final now = DateTime.now();
    final due = reviews
        .where((x) => x.completedAt == null && !x.scheduledAt.isAfter(now))
        .length;
    final completedDue = reviews
        .where((x) => x.completedAt != null && !x.scheduledAt.isAfter(now))
        .length;
    final totalReviews = due + completedDue;
    final reviewScore = totalReviews == 0
        ? null
        : completedDue / totalReviews * 100;

    final finished = attempts.where(
      (x) => x.finishedAt != null && x.answeredQuestions > 0,
    );
    final answered = finished.fold<int>(
      0,
      (sum, x) => sum + x.answeredQuestions,
    );
    final correct = finished.fold<int>(0, (sum, x) => sum + x.correctQuestions);
    final examScore = answered == 0 ? null : correct / answered * 100;

    final values = <double>[mastery, mistakeScore];
    if (reviewScore != null) values.add(reviewScore);
    if (examScore != null) values.add(examScore);

    return (values.reduce((a, b) => a + b) / values.length).round().clamp(
      0,
      100,
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.streak, required this.todayMinutes});

  final int streak;
  final int todayMinutes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [const Color(0xFF0B2747), const Color(0xFF145277)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B2747).withValues(alpha: .18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .22),
                    ),
                  ),
                  child: const BacProBrandMark(size: 38),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BAC PRO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'رحلتك نحو المستقبل',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.notifications_none_rounded, color: Colors.white70),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              'أهلاً بك 👋',
              style: theme.textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              streak > 0
                  ? 'مستمر منذ $streak أيام — حافظ على تقدمك اليوم.'
                  : 'ابدأ أول جلسة اليوم وابنِ عادتك الدراسية.',
              style: const TextStyle(color: Colors.white70, height: 1.4),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _HeaderMetric(
                    icon: Icons.timer_outlined,
                    label: 'اليوم',
                    value: '$todayMinutes د',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _HeaderMetric(
                    icon: Icons.local_fire_department_outlined,
                    label: 'السلسلة',
                    value: '$streak',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderMetric extends StatelessWidget {
  const _HeaderMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFFFD978), size: 21),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: Colors.white60, fontSize: 11),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayPlanCard extends StatelessWidget {
  const _TodayPlanCard({required this.plan, required this.onStart});

  final List<AdaptiveStudyItem> plan;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.today_rounded, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ماذا تدرس اليوم؟',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              plan.isEmpty
                  ? 'سجّل بعض الدروس أو النتائج لنبدأ ببناء خطة مناسبة لك.'
                  : 'هذه أولوياتك الحالية بناءً على مستواك وأخطائك ووقت الدراسة.',
            ),
            const SizedBox(height: 14),
            if (plan.isEmpty)
              OutlinedButton.icon(
                onPressed: onStart,
                icon: const Icon(Icons.auto_awesome),
                label: const Text('افتح الخطة الذكية'),
              )
            else ...[
              ...plan
                  .take(3)
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _PlanItem(item: item),
                    ),
                  ),
              const SizedBox(height: 4),
              FilledButton.icon(
                onPressed: onStart,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('ابدأ خطة اليوم'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlanItem extends StatelessWidget {
  const _PlanItem({required this.item});

  final AdaptiveStudyItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(radius: 15, child: Text(item.priority.toString())),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(item.reason, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            item.minutes.toString() + ' د',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _ExamCountdownCard extends StatelessWidget {
  const _ExamCountdownCard({required this.exams});
  final List<ExamPaper> exams;
  @override
  Widget build(BuildContext context) {
    final upcoming =
        exams
            .where(
              (e) => e.examDate != null && e.examDate!.isAfter(DateTime.now()),
            )
            .toList()
          ..sort((a, b) => a.examDate!.compareTo(b.examDate!));
    if (upcoming.isEmpty) return const SizedBox.shrink();
    final exam = upcoming.first;
    final days = exam.examDate!.difference(DateTime.now()).inDays;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            const Icon(Icons.event_available_rounded, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'الامتحان القادم',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(exam.title),
                ],
              ),
            ),
            Column(
              children: [
                Text(
                  '$days',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Text('يوم'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadinessCard extends StatelessWidget {
  const _ReadinessCard({required this.readiness});

  final int? readiness;

  @override
  Widget build(BuildContext context) {
    final value = readiness?.clamp(0, 100);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            SizedBox(
              width: 62,
              height: 62,
              child: value == null
                  ? const Icon(Icons.insights_rounded, size: 34)
                  : CircularProgressIndicator(
                      value: value / 100,
                      strokeWidth: 7,
                    ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'جاهزيتك الحالية',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    value == null
                        ? 'نحتاج مزيداً من النتائج حتى يكون المؤشر مفيداً.'
                        : value.toString() +
                              '% — يتغير المؤشر مع دراستك ونتائجك.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttentionCard extends StatelessWidget {
  const _AttentionCard({
    required this.dueCards,
    required this.openMistakes,
    required this.pendingTasks,
    required this.onReview,
    required this.onMistakes,
    required this.onTasks,
  });

  final int dueCards;
  final int openMistakes;
  final int pendingTasks;
  final VoidCallback onReview;
  final VoidCallback onMistakes;
  final VoidCallback onTasks;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'أشياء تحتاج انتباهك',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            _AttentionRow(
              icon: Icons.style_outlined,
              title: 'مراجعات مستحقة',
              value: dueCards,
              onTap: onReview,
            ),
            _AttentionRow(
              icon: Icons.error_outline_rounded,
              title: 'أخطاء مفتوحة',
              value: openMistakes,
              onTap: onMistakes,
            ),
            _AttentionRow(
              icon: Icons.pending_actions_rounded,
              title: 'مهام غير مكتملة',
              value: pendingTasks,
              onTap: onTasks,
            ),
          ],
        ),
      ),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final int value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value.toString(),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_left_rounded),
        ],
      ),
      onTap: onTap,
    );
  }
}

class _ProgressSummary extends StatelessWidget {
  const _ProgressSummary({
    required this.subjects,
    required this.lessons,
    required this.todayMinutes,
    required this.streak,
  });

  final int subjects;
  final int lessons;
  final int todayMinutes;
  final int streak;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'ملخص سريع',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _SummaryChip(
                  icon: Icons.menu_book,
                  text: subjects.toString() + ' مواد',
                ),
                _SummaryChip(
                  icon: Icons.auto_stories,
                  text: lessons.toString() + ' دروس',
                ),
                _SummaryChip(
                  icon: Icons.timer_outlined,
                  text: todayMinutes.toString() + ' د اليوم',
                ),
                _SummaryChip(
                  icon: Icons.local_fire_department,
                  text: streak.toString() + ' أيام متتالية',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      leading: CircleAvatar(child: Icon(icon)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_left_rounded),
      onTap: onTap,
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Chip(avatar: Icon(icon, size: 18), label: Text(text));
  }
}

class _LearningReportCard extends StatelessWidget {
  const _LearningReportCard({required this.report});

  final StudentLearningReport report;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'لقطة تعليمية',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(report.headline),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(label: Text('دروس ${report.lessonCount}')),
                Chip(label: Text('متقن ${report.masteredLessons}')),
                Chip(label: Text('ضعيف ${report.weakLessons}')),
                Chip(label: Text('أخطاء ${report.openMistakes}')),
                Chip(label: Text('دقة ${report.examAccuracy}%')),
              ],
            ),
            const SizedBox(height: 8),
            ...report.actions
                .take(2)
                .map(
                  (action) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('• $action'),
                  ),
                ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => context.push(AppRoutes.learningReport),
                icon: const Icon(Icons.article_outlined),
                label: const Text('افتح التقرير الكامل'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
