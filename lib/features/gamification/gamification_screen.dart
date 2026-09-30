import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../database/database_repositories.dart';
import '../../database/app_database.dart';
import '../../core/services/branch_scoped_repositories.dart';
import '../../core/services/gamification/gamification_service.dart';

class GamificationScreen extends ConsumerWidget {
  const GamificationScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final minutes = ref.watch(branchTotalStudyMinutesProvider);
    final completed = (ref.watch(branchTasksProvider).value ?? const []).where((t) => t.completed).length;
    final streak = ref.watch(branchStudyStreakProvider);
    final longestStreak = ref.watch(branchLongestStudyStreakProvider);
    final attempts = ref.watch(branchExamAttemptsProvider).value ?? const <ExamAttempt>[];
    final finished = attempts.where((x) => x.finishedAt != null).toList();
    final correct = finished.fold<int>(0, (sum, x) => sum + x.correctQuestions);
    final answered = finished.fold<int>(0, (sum, x) => sum + x.answeredQuestions);
    final snapshot = GamificationService.snapshot(
      studyMinutes: minutes,
      completedTasks: completed,
      examAttempts: finished.length,
      correctAnswers: correct,
      answeredAnswers: answered,
      currentStreak: streak,
      longestStreak: longestStreak,
    );
    final badges = GamificationService.badges(snapshot);
    return Scaffold(
      appBar: AppBar(title: const Text('إنجازاتك')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
            Text('المستوى ${snapshot.level}', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: snapshot.levelProgress),
            const SizedBox(height: 8),
            Text('${snapshot.points} نقطة • ${snapshot.pointsIntoLevel}/100 للمستوى التالي'),
          ]))),
          const SizedBox(height: 12),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('تحدي اليوم', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(snapshot.currentStreak > 0 ? 'حافظ على السلسلة اليوم: أنجز جلسة دراسة واحدة على الأقل.' : 'ابدأ سلسلة جديدة: أنجز أول جلسة دراسة اليوم.'),
          ]))),
          Card(child: Column(children: [
            ListTile(leading: const Icon(Icons.timer), title: Text('${snapshot.studyMinutes} دقيقة دراسة')),
            ListTile(leading: const Icon(Icons.task_alt), title: Text('${snapshot.completedTasks} مهمة مكتملة')),
            ListTile(leading: const Icon(Icons.local_fire_department), title: Text('${snapshot.currentStreak} أيام متتالية')),
            ListTile(leading: const Icon(Icons.emoji_events_outlined), title: Text('أطول سلسلة: ${snapshot.longestStreak} أيام')),
            ListTile(leading: const Icon(Icons.assignment), title: Text('${snapshot.examAttempts} محاكاة مكتملة')),
            ListTile(leading: const Icon(Icons.check_circle), title: Text(snapshot.accuracy == null ? 'لا توجد دقة امتحانية بعد' : 'الدقة ${((snapshot.accuracy ?? 0) * 100).round()}%')),
          ])),
          const SizedBox(height: 12),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('الشارات', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (badges.isEmpty) const Text('أكمل جلسة دراسة أو مهمة لفتح أول شارة.')
            else ...badges.map((badge) => ListTile(leading: const Icon(Icons.workspace_premium), title: Text(badge), contentPadding: EdgeInsets.zero)),
          ]))),
        ],
      ),
    );
  }
}
