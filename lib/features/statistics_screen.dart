import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_repositories.dart';
import '../../core/services/branch_scoped_repositories.dart';
import 'mistakes/mistakes_repository.dart';

import '../../core/widgets/bac_pro_brand_mark.dart';

class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions =
        ref.watch(branchStudySessionsProvider).value ?? const <StudySession>[];
    final tasks = ref.watch(branchTasksProvider).value ?? const <Task>[];
    final focus = sessions.where((s) => s.isFocusSession).toList();
    final subjects =
        ref.watch(branchSubjectsProvider).value ?? const <Subject>[];
    final lessons = ref.watch(branchLessonsProvider).value ?? const <Lesson>[];
    final mistakes =
        ref.watch(branchMistakesProvider).value ?? const <Mistake>[];
    final attempts =
        ref.watch(branchExamAttemptsProvider).value ?? const <ExamAttempt>[];
    final papers =
        ref.watch(branchExamPapersProvider).value ?? const <ExamPaper>[];
    final total = focus.fold<int>(0, (sum, s) => sum + s.durationMinutes);
    final completed = tasks.where((t) => t.completed).length;
    final now = DateTime.now();
    final today = focus
        .where(
          (s) =>
              s.startedAt.year == now.year &&
              s.startedAt.month == now.month &&
              s.startedAt.day == now.day,
        )
        .fold<int>(0, (sum, s) => sum + s.durationMinutes);
    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.all(8),
          child: BacProBrandMark(size: 40),
        ),
        title: const Text('الإحصائيات'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: _Stat(
                  'إجمالي التركيز',
                  '${total ~/ 60}س ${total % 60}د',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _Stat('اليوم', '${today}د')),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _Stat('الجلسات', '${focus.length}')),
              const SizedBox(width: 8),
              Expanded(child: _Stat('المهام المكتملة', '${completed}')),
            ],
          ),

          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'الصورة الأكاديمية حسب المادة',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  if (subjects.isEmpty)
                    const Text('أضف مواد ودروساً لتظهر المقارنة الفعلية.')
                  else
                    ...subjects.map((subject) {
                      final subjectLessons = lessons
                          .where((l) => l.subjectId == subject.id)
                          .toList();
                      final mastery = subjectLessons.isEmpty
                          ? 0
                          : (subjectLessons.fold<int>(
                                      0,
                                      (sum, lesson) => sum + lesson.mastery,
                                    ) /
                                    subjectLessons.length)
                                .round()
                                .clamp(0, 100);
                      final studyMinutes = focus
                          .where((s) => s.subjectId == subject.id)
                          .fold<int>(0, (sum, s) => sum + s.durationMinutes);
                      final openMistakes = mistakes
                          .where(
                            (m) => m.subjectId == subject.id && m.mastery < 80,
                          )
                          .length;
                      final subjectPaperIds = papers
                          .where((paper) => paper.subjectId == subject.id)
                          .map((paper) => paper.id)
                          .toSet();
                      final subjectAttempts = attempts.where(
                        (a) =>
                            a.paperId != null &&
                            subjectPaperIds.contains(a.paperId) &&
                            a.finishedAt != null &&
                            a.answeredQuestions > 0,
                      );
                      final examAnswered = subjectAttempts.fold<int>(
                        0,
                        (sum, attempt) => sum + attempt.answeredQuestions,
                      );
                      final examCorrect = subjectAttempts.fold<int>(
                        0,
                        (sum, attempt) => sum + attempt.correctQuestions,
                      );
                      final examAccuracy = examAnswered == 0
                          ? null
                          : (examCorrect / examAnswered * 100).round();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              subject.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'إتقان $mastery% • دراسة $studyMinutesد • أخطاء مفتوحة $openMistakes'
                              '${examAccuracy == null ? '' : ' • دقة الامتحانات $examAccuracy%'}',
                            ),
                            const SizedBox(height: 5),
                            LinearProgressIndicator(
                              value: mastery / 100,
                              minHeight: 7,
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'ما الذي يجب أن تفعله الآن؟',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ..._actions(subjects, lessons, mistakes, attempts),
                  const SizedBox(height: 16),
                  const Text(
                    'آخر 7 أيام',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  ...List.generate(7, (i) {
                    final day = DateTime(
                      now.year,
                      now.month,
                      now.day,
                    ).subtract(Duration(days: 6 - i));
                    final m = focus
                        .where(
                          (s) =>
                              s.startedAt.year == day.year &&
                              s.startedAt.month == day.month &&
                              s.startedAt.day == day.day,
                        )
                        .fold<int>(0, (sum, s) => sum + s.durationMinutes);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 70,
                            child: Text('${day.day}/${day.month}'),
                          ),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: (m / 180).clamp(0, 1).toDouble(),
                              minHeight: 8,
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(width: 40, child: Text('${m}د')),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _actions(
    List<Subject> subjects,
    List<Lesson> lessons,
    List<Mistake> mistakes,
    List<ExamAttempt> attempts,
  ) {
    final weak = lessons.where((l) => l.mastery < 60).length;
    final open = mistakes.where((m) => m.mastery < 80).length;
    final finished = attempts
        .where((a) => a.finishedAt != null && a.answeredQuestions > 0)
        .toList();
    final accuracy = finished.isEmpty
        ? 0
        : (finished.fold<int>(0, (s, a) => s + a.correctQuestions) /
                  finished.fold<int>(0, (s, a) => s + a.answeredQuestions) *
                  100)
              .round();
    final items = <String>[];
    if (open > 0) items.add('راجع $open أخطاء مفتوحة');
    if (weak > 0) items.add('ثبّت $weak دروس منخفضة الإتقان');
    if (accuracy < 70 && finished.isNotEmpty)
      items.add('حل أسئلة تدريبية إضافية');
    if (items.isEmpty) items.add('حافظ على المراجعة والدراسة اليومية');
    return items
        .take(3)
        .map(
          (x) => ListTile(
            leading: const Icon(Icons.arrow_back_rounded),
            title: Text(x),
            contentPadding: EdgeInsets.zero,
          ),
        )
        .toList();
  }
}

class _Stat extends StatelessWidget {
  final String title, value;
  const _Stat(this.title, this.value);
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text(value, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(title),
        ],
      ),
    ),
  );
}
