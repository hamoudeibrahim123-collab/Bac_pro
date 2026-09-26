import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../database/database_repositories.dart';
import '../../database/app_database.dart';
import '../../core/services/study_intelligence/adaptive_study_engine.dart';
import '../exams/exam_attempt_repository.dart';
import '../exams/exam_paper_repository.dart';
import '../mistakes/mistakes_repository.dart';

class SmartStudyScreen extends ConsumerStatefulWidget {
  const SmartStudyScreen({super.key});
  @override
  ConsumerState<SmartStudyScreen> createState() => _SmartStudyScreenState();
}

class _SmartStudyScreenState extends ConsumerState<SmartStudyScreen> {
  int minutes = 90;
  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(subjectsProvider).value ?? const [];
    final lessons = ref.watch(lessonsProvider).value ?? const [];
    final mistakes = ref.watch(mistakesProvider).value ?? const [];
    final sessions = ref.watch(studySessionsProvider).value ?? const [];
    final tasks = ref.watch(tasksProvider).value ?? const [];
    final exams = ref.watch(examPapersProvider).value ?? const [];
    final reviews = ref.watch(reviewsProvider).value ?? const <Review>[];
    final attempts =
        ref.watch(examAttemptsProvider).value ?? const <ExamAttempt>[];
    final plan = AdaptiveStudyEngine.build(
      subjects: subjects,
      lessons: lessons,
      mistakes: mistakes,
      sessions: sessions,
      tasks: tasks,
      reviews: reviews,
      exams: exams,
      examAttempts: attempts,
      availableMinutes: minutes,
    );
    final totalLessons = lessons.length;
    final mastered = lessons.where((x) => x.mastery >= 80).length;
    final mastery = totalLessons == 0
        ? 0
        : (mastered / totalLessons * 100).round();
    final weak = subjects.where((s) {
      final ls = lessons.where((l) => l.subjectId == s.id).toList();
      final m = ls.isEmpty
          ? 0
          : (ls.fold<int>(0, (a, b) => a + b.mastery) / ls.length).round();
      return m < s.targetMastery;
    }).length;
    final finished = attempts
        .where((x) => x.finishedAt != null && x.answeredQuestions > 0)
        .toList();
    final answered = finished.fold<int>(0, (s, x) => s + x.answeredQuestions);
    final correct = finished.fold<int>(0, (s, x) => s + x.correctQuestions);
    final accuracy = answered == 0 ? null : correct / answered * 100;
    final mistakeScore = lessons.isEmpty
        ? null
        : (100 -
                  (mistakes.where((m) => m.mastery < 80).length /
                      lessons.length *
                      100))
              .clamp(0, 100)
              .toDouble();
    final due = reviews
        .where(
          (r) =>
              r.completedAt == null && !r.scheduledAt.isAfter(DateTime.now()),
        )
        .length;
    final completedDue = reviews
        .where(
          (r) =>
              r.completedAt != null && !r.scheduledAt.isAfter(DateTime.now()),
        )
        .length;
    final reviewScore = due + completedDue == 0
        ? null
        : completedDue / (due + completedDue) * 100;
    final examScore = finished.isEmpty
        ? null
        : finished
                  .map((x) => x.correctQuestions / x.answeredQuestions * 100)
                  .reduce((a, b) => a + b) /
              finished.length;
    final readinessValues = <double>[mastery.toDouble()];
    if (accuracy != null) readinessValues.add(accuracy);
    if (mistakeScore != null) readinessValues.add(mistakeScore);
    if (reviewScore != null) readinessValues.add(reviewScore);
    if (examScore != null) readinessValues.add(examScore);
    final readiness = readinessValues.length < 3
        ? null
        : (readinessValues.reduce((a, b) => a + b) / readinessValues.length)
              .round()
              .clamp(0, 100);
    return Scaffold(
      appBar: AppBar(title: const Text('المحرك الدراسي الذكي')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'خطة تكيفية حقيقية',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'تعتمد على الإتقان والأخطاء ووقت الدراسة المسجل، وليست بيانات تجريبية.',
                  ),
                  Row(
                    children: [
                      const Text('الوقت المتاح: '),
                      DropdownButton<int>(
                        value: minutes,
                        items: [30, 60, 90, 120, 180]
                            .map(
                              (x) => DropdownMenuItem(
                                value: x,
                                child: Text(x.toString() + ' دقيقة'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => minutes = v ?? 90),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: SizedBox(
                width: 34,
                height: 34,
                child: readiness == null
                    ? const Icon(Icons.info_outline)
                    : CircularProgressIndicator(value: readiness / 100),
              ),
              title: Text(
                readiness == null
                    ? 'الجاهزية: بيانات غير كافية'
                    : 'مؤشر الجاهزية: ' + readiness.toString() + '%',
              ),
              subtitle: Text(
                'يعتمد على بيانات المنهج والامتحانات والأخطاء والمراجعة. إتقان: ' +
                    mastery.toString() +
                    '% • مواد تحت الهدف: ' +
                    weak.toString(),
              ),
            ),
          ),
          if (plan.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'لا توجد إشارة كافية لبناء خطة. أضف مواد ودروساً وسجّل جلسات دراسة.',
                ),
              ),
            ),
          ...plan.map(
            (x) => Card(
              child: ListTile(
                leading: CircleAvatar(child: Text(x.priority.toString())),
                title: Text(x.title),
                subtitle: Text(
                  x.reason + ' • ' + x.minutes.toString() + ' دقيقة',
                ),
                trailing: const Icon(Icons.arrow_forward_rounded),
                onTap: () => _openAction(context, x),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const _AttemptAnalysis(),
        ],
      ),
    );
  }

  void _openAction(BuildContext context, AdaptiveStudyItem item) {
    String route;
    Map<String, String>? query;

    switch (item.action) {
      case AdaptiveStudyAction.reviewMistakes:
        route = AppRoutes.mistakes;
      case AdaptiveStudyAction.spacedReview:
        route = AppRoutes.reviews;
      case AdaptiveStudyAction.practiceQuestions:
        route = AppRoutes.questions;
        query = {'subjectId': item.subjectId.toString()};
        if (item.lessonId != null) {
          query['lessonId'] = item.lessonId.toString();
        }
      case AdaptiveStudyAction.focusLesson:
        route = AppRoutes.pomodoro;
        query = {'subjectId': item.subjectId.toString()};
        if (item.lessonId != null) {
          query['lessonId'] = item.lessonId.toString();
        }
    }

    if (query == null) {
      context.push(route);
    } else {
      context.push(Uri(path: route, queryParameters: query).toString());
    }
  }
}

class _AttemptAnalysis extends ConsumerWidget {
  const _AttemptAnalysis();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return StreamBuilder(
      stream: ref.watch(examAttemptRepositoryProvider).watchAll(),
      builder: (context, snap) {
        final items = snap.data ?? const [];
        final finished = items.where((x) => x.finishedAt != null).toList();
        if (finished.isEmpty)
          return const Card(
            child: ListTile(
              title: Text('تحليل الامتحانات'),
              subtitle: Text('بعد إنهاء محاكاة امتحان سيظهر التحليل هنا.'),
            ),
          );
        final correct = finished.fold<int>(0, (s, x) => s + x.correctQuestions);
        final answered = finished.fold<int>(
          0,
          (s, x) => s + x.answeredQuestions,
        );
        final pct = answered == 0 ? 0 : (correct / answered * 100).round();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'تحليل الأداء الامتحاني',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text('المحاولات المكتملة: ' + finished.length.toString()),
                Text(
                  'الإجابات الصحيحة: ' +
                      correct.toString() +
                      ' من ' +
                      answered.toString() +
                      ' (' +
                      pct.toString() +
                      '%)',
                ),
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
      },
    );
  }
}
