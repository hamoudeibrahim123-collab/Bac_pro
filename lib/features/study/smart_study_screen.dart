import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/router/app_router.dart';
import '../../database/database_repositories.dart';
import '../../database/app_database.dart';
import '../../core/services/study_intelligence/adaptive_study_engine.dart';
import '../../core/services/study_intelligence/learning_intelligence_v2.dart';
import '../../core/services/lesson_prerequisite_store.dart';
import '../../core/services/branch_scoped_repositories.dart';
import '../../core/services/student_branch_context.dart';
import '../exams/exam_attempt_repository.dart';
import '../exams/exam_paper_repository.dart';
import '../mistakes/mistakes_repository.dart';

class SmartStudyScreen extends ConsumerStatefulWidget {
  const SmartStudyScreen({super.key});
  @override ConsumerState<SmartStudyScreen> createState() => _SmartStudyScreenState();
}
class _SmartStudyScreenState extends ConsumerState<SmartStudyScreen> {
  int minutes = 90;
  int dailyGoal = 90;
  final Set<String> completedPlanItems = {};

  @override
  void initState() {
    super.initState();
    _loadDailyPlanState();
  }

  Future<void> _loadDailyPlanState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedGoal = prefs.getInt('daily_study_goal');
      final dayKey = _dayKey(DateTime.now());
      final branch = prefs.getString('onboarding_branch') ?? 'unknown';
      final storedDay = prefs.getString('plan_day_$branch');
      final storedItems =
          prefs.getStringList('plan_completed_items_$branch') ?? <String>[];
      if (!mounted) return;
      setState(() {
        dailyGoal = (storedGoal ?? 90).clamp(30, 360);
        minutes = dailyGoal;
        if (storedDay == dayKey) completedPlanItems.addAll(storedItems);
      });
    } catch (_) {
      // Keep the in-memory defaults if local preferences are unavailable.
    }
  }

  String _dayKey(DateTime date) => '${date.year}-${date.month}-${date.day}';

  Future<void> _togglePlanItem(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final branch = prefs.getString('onboarding_branch') ?? 'unknown';
      final nextItems = {...completedPlanItems};
      if (nextItems.contains(key)) {
        nextItems.remove(key);
      } else {
        nextItems.add(key);
      }

      await prefs.setString('plan_day_$branch', _dayKey(DateTime.now()));
      await prefs.setStringList(
        'plan_completed_items_$branch',
        nextItems.toList(growable: false),
      );
      if (!mounted) return;
      setState(() {
        completedPlanItems
          ..clear()
          ..addAll(nextItems);
      });
      ref.invalidate(branchMistakesProvider);
      ref.invalidate(branchReviewsProvider);
      ref.invalidate(branchStudySessionsProvider);
      ref.invalidate(branchExamAttemptsProvider);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ حالة الخطة: $error')),
      );
    }
  }

  @override Widget build(BuildContext context) {
    final subjects = ref.watch(branchSubjectsProvider).value ?? const [];
    final lessons = ref.watch(branchLessonsProvider).value ?? const [];
    final mistakes = ref.watch(branchMistakesProvider).value ?? const [];
    final sessions = ref.watch(branchStudySessionsProvider).value ?? const [];
    final tasks = ref.watch(branchTasksProvider).value ?? const [];
    final exams = ref.watch(branchExamPapersProvider).value ?? const [];
    final reviews = ref.watch(branchReviewsProvider).value ?? const <Review>[];
    final attempts = ref.watch(branchExamAttemptsProvider).value ?? const <ExamAttempt>[];
    final diagnosticScores = ref.watch(diagnosticScoresProvider).value ?? const <int, int>{};
    final branchDiagnosticScore = ref.watch(branchDiagnosticScoreProvider).value;
    final lessonPrerequisites = ref.watch(lessonPrerequisitesProvider).value ?? const <int, List<int>>{};
    final studyLoad = StudyLoadAnalyzer.analyze(
      sessions: [
        for (final session in sessions)
          (
            startedAt: session.startedAt,
            durationMinutes: session.durationMinutes,
          ),
      ],
      dailyCapacityMinutes: dailyGoal,
    );
    final plan = AdaptiveStudyEngine.build(subjects: subjects, lessons: lessons, mistakes: mistakes, sessions: sessions, tasks: tasks, reviews: reviews, exams: exams, examAttempts: attempts, diagnosticScores: diagnosticScores, lessonPrerequisites: lessonPrerequisites, branchDiagnosticScore: branchDiagnosticScore, availableMinutes: minutes);
    final totalLessons = lessons.length;
    final mastered = lessons.where((x) => x.mastery >= 80).length;
    final mastery = totalLessons == 0 ? 0 : (mastered / totalLessons * 100).round();
    final weak = subjects.where((s) {
      final ls = lessons.where((l) => l.subjectId == s.id).toList();
      final m = ls.isEmpty ? 0 : (ls.fold<int>(0, (a, b) => a + b.mastery) / ls.length).round();
      return m < s.targetMastery;
    }).length;
    final finished = attempts.where((x) => x.finishedAt != null && x.answeredQuestions > 0).toList();
    final answered = finished.fold<int>(0, (s, x) => s + x.answeredQuestions);
    final correct = finished.fold<int>(0, (s, x) => s + x.correctQuestions);
    final accuracy = answered == 0 ? null : correct / answered * 100;
    final mistakeScore = lessons.isEmpty ? null : (100 - (mistakes.where((m) => m.mastery < 80).length / lessons.length * 100)).clamp(0, 100).toDouble();
    final due = reviews.where((r) => r.completedAt == null && !r.scheduledAt.isAfter(DateTime.now())).length;
    final completedDue = reviews.where((r) => r.completedAt != null && !r.scheduledAt.isAfter(DateTime.now())).length;
    final reviewScore = due + completedDue == 0 ? null : completedDue / (due + completedDue) * 100;
    final scoredExams = finished.where((x) => x.answeredQuestions > 0).toList();
    final examScore = scoredExams.isEmpty
        ? null
        : scoredExams.map((x) => (x.correctQuestions / x.answeredQuestions * 100).clamp(0, 100)).reduce((a, b) => a + b) / scoredExams.length;
    final readinessValues = <double>[mastery.toDouble()];
    if (accuracy != null) readinessValues.add(accuracy);
    if (mistakeScore != null) readinessValues.add(mistakeScore);
    if (reviewScore != null) readinessValues.add(reviewScore);
    if (examScore != null) readinessValues.add(examScore);
    final readiness = readinessValues.length < 3 ? null : (readinessValues.reduce((a, b) => a + b) / readinessValues.length).round().clamp(0, 100);
    final completedCount = plan.where((x) => completedPlanItems.contains('${x.subjectId}:${x.lessonId}:${x.action.name}')).length;
    final planProgress = plan.isEmpty ? 0.0 : completedCount / plan.length;
    return Scaffold(appBar: AppBar(title: const Text('خطة اليوم')), body: ListView(padding: const EdgeInsets.all(16), children: [
      Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('خطة اليوم', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('هدفك اليوم: $dailyGoal دقيقة • أنجزت $completedCount من ${plan.length} مهام'),
        const SizedBox(height: 10),
        LinearProgressIndicator(value: planProgress),
        const SizedBox(height: 12),
        const Text('تتغير الأولويات حسب الإتقان والأخطاء والمراجعات والامتحانات الأخيرة.'),
        Row(children: [const Text('الوقت المتاح: '), DropdownButton<int>(value: minutes, items: [30,60,90,120,180].map((x) => DropdownMenuItem(value: x, child: Text(x.toString() + ' دقيقة'))).toList(), onChanged: (v) => setState(() => minutes = v ?? 90))])
      ]))),
      Card(
        child: ListTile(
          leading: Icon(
            studyLoad.suggestBreak
                ? Icons.battery_alert
                : Icons.battery_charging_full,
            color: studyLoad.suggestBreak
                ? Theme.of(context).colorScheme.error
                : null,
          ),
          title: Text(
            studyLoad.suggestBreak
                ? 'حمل دراسي مرتفع — خذ استراحة'
                : 'وتيرة الدراسة ضمن قدرتك المعلنة',
          ),
          subtitle: Text(
            'آخر 7 أيام: ${studyLoad.minutesLastSevenDays} دقيقة '
            '• المتوسط اليومي: ${studyLoad.averageMinutesPerDay} دقيقة '
            '• قدرتك: ${studyLoad.capacityMinutesPerDay} دقيقة/يوم',
          ),
        ),
      ),
      Card(child: ListTile(leading: SizedBox(width: 34, height: 34, child: readiness == null ? const Icon(Icons.info_outline) : CircularProgressIndicator(value: readiness / 100)), title: Text(readiness == null ? 'الجاهزية: بيانات غير كافية' : 'مؤشر الجاهزية: ' + readiness.toString() + '%'), subtitle: Text('يعتمد على بيانات المنهج والامتحانات والأخطاء والمراجعة. إتقان: ' + mastery.toString() + '% • مواد تحت الهدف: ' + weak.toString()))),
      if (plan.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('لا توجد إشارة كافية لبناء خطة. أضف مواد ودروساً وسجّل جلسات دراسة.'))),
      ...plan.map((x) {
        final key = '${x.subjectId}:${x.lessonId}:${x.action.name}';
        final done = completedPlanItems.contains(key);
        return Card(
          child: ListTile(
            leading: CircleAvatar(child: Text(x.priority.toString())),
            title: Text(x.title, style: TextStyle(decoration: done ? TextDecoration.lineThrough : null)),
            subtitle: Text(
              x.unmetPrerequisiteLessonIds.isEmpty
                  ? '${x.reason} • ${x.minutes} دقيقة'
                  : '${x.reason} • المتطلبات السابقة: ${x.unmetPrerequisiteLessonIds.join('، ')} • ${x.minutes} دقيقة',
            ),
            trailing: IconButton(
              tooltip: done ? 'إلغاء الإنجاز' : 'تمت المهمة',
              icon: Icon(done ? Icons.check_circle : Icons.radio_button_unchecked),
              onPressed: () => _togglePlanItem(key),
            ),
            onTap: () => _openAction(context, x),
          ),
        );
      }),
      const SizedBox(height: 8), const _AttemptAnalysis(),
    ]));
  }

  void _openAction(BuildContext context, AdaptiveStudyItem item) {
    if (item.action == AdaptiveStudyAction.focusLesson && item.lessonId != null) {
      context.push(AppRoutes.lessonFocusFor(item.lessonId!));
      return;
    }
    final route = switch (item.action) {
      AdaptiveStudyAction.reviewMistakes => AppRoutes.mistakes,
      AdaptiveStudyAction.spacedReview => AppRoutes.reviews,
      AdaptiveStudyAction.practiceQuestions => AppRoutes.questions,
      AdaptiveStudyAction.focusLesson => AppRoutes.subjects,
    };
    context.push(route);
  }
}
class _AttemptAnalysis extends ConsumerWidget {
  const _AttemptAnalysis();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(branchExamAttemptsProvider).value ?? const <ExamAttempt>[];
    final finished = items.where((x) => x.finishedAt != null).toList();
    if (finished.isEmpty) {
      return const Card(
        child: ListTile(
          title: Text('تحليل الامتحانات'),
          subtitle: Text('بعد إنهاء محاكاة امتحان سيظهر التحليل هنا.'),
        ),
      );
    }
    final correct = finished.fold<int>(0, (sum, x) => sum + x.correctQuestions);
    final answered = finished.fold<int>(0, (sum, x) => sum + x.answeredQuestions);
    final pct = answered == 0 ? 0 : (correct / answered * 100).round();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('تحليل الأداء الامتحاني', style: TextStyle(fontWeight: FontWeight.bold)),
            Text('المحاولات المكتملة: ${finished.length}'),
            Text('الإجابات الصحيحة: $correct من $answered ($pct%)'),
            Text(
              pct < 60
                  ? 'تحتاج إلى زيادة التدريب على الأسئلة.'
                  : pct < 80
                      ? 'ركّز على الأخطاء المتكررة.'
                      : 'أداؤك جيد؛ حافظ على المراجعة وحسّن السرعة.',
            ),
          ],
        ),
      ),
    );
  }
}
