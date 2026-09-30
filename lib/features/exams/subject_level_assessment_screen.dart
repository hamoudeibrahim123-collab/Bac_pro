import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/router/app_router.dart';
import '../../core/services/branch_subject_filter.dart';
import '../../database/app_database.dart';
import '../mistakes/mistakes_repository.dart';
import '../questions/questions_repository.dart';
import '../subjects/subjects_screen.dart';

class SubjectLevelAssessmentScreen extends ConsumerStatefulWidget {
  const SubjectLevelAssessmentScreen({super.key});

  @override
  ConsumerState<SubjectLevelAssessmentScreen> createState() =>
      _SubjectLevelAssessmentScreenState();
}

class _SubjectLevelAssessmentScreenState
    extends ConsumerState<SubjectLevelAssessmentScreen> {
  Subject? _subject;
  List<Question> _questions = const [];
  String? _branch;
  int _index = 0;
  int _correct = 0;
  String? _selected;
  bool _answered = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _loadBranch();
  }

  Future<void> _loadBranch() async {
    final prefs = await SharedPreferences.getInstance();
    final branch = prefs.getString('onboarding_branch');
    if (!mounted) return;
    setState(() => _branch = branch);
  }

  void _start(Subject subject, List<Question> source) {
    final pool = source
        .where((q) => q.subjectId == subject.id)
        .toList()
      ..sort((a, b) => a.difficulty.compareTo(b.difficulty));
    final selected = [...pool]..shuffle(Random(subject.id));
    setState(() {
      _subject = subject;
      _questions = selected.take(min(8, selected.length)).toList();
      _index = 0;
      _correct = 0;
      _selected = null;
      _answered = false;
      _finished = false;
    });
  }

  Future<void> _answer(String value) async {
    if (_answered || _finished) return;
    final q = _questions[_index];
    final correct =
        value.trim().toLowerCase() == q.answer.trim().toLowerCase();
    setState(() {
      _selected = value;
      _answered = true;
      if (correct) _correct++;
    });
    await ref
        .read(mistakesActionsProvider)
        .recordQuestionOutcome(question: q, correct: correct);
  }

  Future<void> _finishAssessment() async {
    final score = ((_correct / _questions.length) * 100).round();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('subject_level_score_${_subject!.id}', score);
    if (!mounted) return;
    setState(() => _finished = true);
  }

  void _next() {
    if (_index + 1 >= _questions.length) {
      _finishAssessment();
    } else {
      setState(() {
        _index++;
        _selected = null;
        _answered = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(subjectsProvider);
    final questions = ref.watch(questionsProvider);

    if (_branch == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('تحديد مستوى المواد')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.school_outlined, size: 56),
                const SizedBox(height: 16),
                const Text(
                  'لازم نعرف فرعك أولاً',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'اختر علمي أو أدبي حتى نعرض لك المواد والأسئلة المناسبة لفرعك فقط.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => context.go(AppRoutes.onboarding),
                  child: const Text('تحديد الفرع'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('تحديد مستوى المواد • $_branch'),
      ),
      body: subjects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذر تحميل المواد: $e')),
        data: (items) => questions.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('تعذر تحميل بنك الأسئلة: $e')),
          data: (source) => _body(items, source),
        ),
      ),
    );
  }

  Widget _body(List<Subject> subjects, List<Question> source) {
    if (_subject == null) {
      final branchSubjects = subjects
          .where(
            (subject) => BranchSubjectFilter.matches(
              branch: _branch!,
              subjectName: subject.name,
            ),
          )
          .toList();

      if (branchSubjects.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'ما في مواد مربوطة بهذا الفرع حالياً. أضف مواد الفرع أو حمّل بنك الأسئلة الخاص به أولاً.',
              textAlign: TextAlign.center,
            ),
          ),
        );
      }

      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.speed_rounded, size: 44),
                  const SizedBox(height: 10),
                  Text(
                    'اختبار سريع لفرع $_branch',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'أسئلة قصيرة وسهلة إلى متوسطة، حوالي 8 أسئلة لكل مادة. النتيجة من 100 وتساعدك تعرف نقطة البداية بدون ضغط.',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          ...branchSubjects.map((subject) {
            final count =
                source.where((q) => q.subjectId == subject.id).length;
            return Card(
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.menu_book),
                ),
                title: Text(subject.name),
                subtitle: Text(
                  count < 3
                      ? 'الأسئلة المتاحة: $count — نحتاج بنك أسئلة أكبر لنتيجة أدق.'
                      : 'اختبار سريع • النتيجة من 100',
                ),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap:
                    count < 3 ? null : () => _start(subject, source),
              ),
            );
          }),
        ],
      );
    }

    return _finished ? _result() : _exam();
  }

  Widget _exam() {
    final q = _questions[_index];
    final options = _options(q);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          '${_subject!.name} • $_branch',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: (_index + 1) / _questions.length),
        const SizedBox(height: 8),
        Text('السؤال ${_index + 1} من ${_questions.length}'),
        const SizedBox(height: 24),
        Text(
          q.question,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 22),
        ...options.map(
          (o) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OutlinedButton(
              onPressed: _answered ? null : () => _answer(o),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(o),
                ),
              ),
            ),
          ),
        ),
        if (_answered) ...[
          const SizedBox(height: 8),
          Text(
            _selected!.trim().toLowerCase() == q.answer.trim().toLowerCase()
                ? 'إجابة صحيحة ✓'
                : 'الإجابة الصحيحة: ${q.answer}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          if (q.explanation?.trim().isNotEmpty == true)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(q.explanation!),
            ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _next,
            child: Text(
              _index + 1 == _questions.length
                  ? 'احسب مستواي'
                  : 'السؤال التالي',
            ),
          ),
        ],
      ],
    );
  }

  List<String> _options(Question q) {
    if (q.optionsJson?.isNotEmpty == true) {
      try {
        final values = jsonDecode(q.optionsJson!) as List;
        final options = values.map((e) => '$e').toList();
        if (options.length >= 2) return options;
      } catch (_) {}
    }
    return [q.answer, 'لا أعرف', 'إجابة أخرى'];
  }

  Widget _result() {
    final score = ((_correct / _questions.length) * 100).round();
    final label = score >= 80
        ? 'مستوى قوي'
        : score >= 60
            ? 'مستوى متوسط'
            : score >= 40
                ? 'تحتاج تثبيت الأساسيات'
                : 'ابدأ من الأساسيات';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.insights_rounded, size: 70),
            const SizedBox(height: 14),
            Text(
              '${_subject!.name}: $score/100',
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            Text('$_correct من ${_questions.length} إجابات صحيحة'),
            const SizedBox(height: 18),
            const Text(
              'هذه النتيجة تقديرية لتحديد نقطة البداية، وليست حكماً نهائياً على مستواك.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => setState(() {
                _subject = null;
                _questions = const [];
                _finished = false;
              }),
              child: const Text('اختبار مادة أخرى'),
            ),
            TextButton(
              onPressed: () => context.go(AppRoutes.dashboard),
              child: const Text('العودة للوحة'),
            ),
          ],
        ),
      ),
    );
  }
}
