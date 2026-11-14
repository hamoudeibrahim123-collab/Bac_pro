import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_router.dart';
import '../../database/app_database.dart';
import '../../core/services/branch_scoped_repositories.dart';
import '../../core/services/student_branch_context.dart';
import '../mistakes/mistakes_repository.dart';
import '../questions/questions_repository.dart';

class DiagnosticExamScreen extends ConsumerStatefulWidget {
  const DiagnosticExamScreen({super.key});
  @override
  ConsumerState<DiagnosticExamScreen> createState() => _DiagnosticExamScreenState();
}

class _DiagnosticExamScreenState extends ConsumerState<DiagnosticExamScreen> {
  List<Question> _questions = [];
  int _index = 0, _correct = 0;
  String? _selected;
  bool _answered = false, _finished = false;
  Future<void>? _scoreFuture;

  void _start(List<Question> source) {
    final items = [...source]..shuffle(Random());
    setState(() {
      _questions = items.take(min(10, items.length)).toList();
      _index = 0; _correct = 0; _selected = null;
      _answered = false; _finished = false; _scoreFuture = null;
    });
  }

  Future<void> _answer(String value) async {
    if (_answered || _finished) return;
    final q = _questions[_index];
    final correct = value.trim().toLowerCase() == q.answer.trim().toLowerCase();
    try {
      await ref
          .read(mistakesActionsProvider)
          .recordQuestionOutcome(question: q, correct: correct, source: 'diagnostic');
      if (!mounted) return;
      setState(() {
        _selected = value;
        _answered = true;
        if (correct) _correct++;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تسجيل نتيجة السؤال: $error')),
        );
      }
    }
  }

  void _next() {
    if (_index + 1 >= _questions.length) {
      final percent = _questions.isEmpty ? 0 : ((_correct / _questions.length) * 100).round();
      _scoreFuture = _persistDiagnosticScore(percent);
      setState(() => _finished = true);
    } else {
      setState(() { _index++; _selected = null; _answered = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(branchQuestionsProvider);
    return async.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('تعذر تحميل أسئلة التشخيص: $e'))),
      data: (questions) {
        if (_questions.isEmpty && !_finished && questions.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _questions.isEmpty) _start(questions);
          });
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (questions.isEmpty) {
          return const Scaffold(body: Center(child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('لا توجد أسئلة كافية للتشخيص بعد. أضف أسئلة من بنك الأسئلة أولاً.'),
          )));
        }
        return _finished ? _result() : _exam();
      },
    );
  }

  Widget _exam() {
    final q = _questions[_index];
    List<String> options = [];
    if (q.optionsJson != null && q.optionsJson!.isNotEmpty) {
      try { options = (jsonDecode(q.optionsJson!) as List).map((e) => '$e').toList(); } catch (_) {}
    }
    if (options.isEmpty) options = [q.answer, 'لا أعرف', 'إجابة أخرى'];
    return Scaffold(
      appBar: AppBar(title: Text('التشخيص ${_index + 1}/${_questions.length}')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        LinearProgressIndicator(value: (_index + 1) / _questions.length),
        const SizedBox(height: 28),
        Text(q.question, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 24),
        ...options.map((o) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: OutlinedButton(
            onPressed: _answered ? null : () => _answer(o),
            child: Align(alignment: AlignmentDirectional.centerStart, child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14), child: Text(o),
            )),
          ),
        )),
        if (_answered) ...[
          const SizedBox(height: 12),
          Text(
            _selected!.trim().toLowerCase() == q.answer.trim().toLowerCase()
                ? 'إجابة صحيحة ✓' : 'الإجابة الصحيحة: ${q.answer}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (q.explanation != null) Padding(
            padding: const EdgeInsets.only(top: 8), child: Text(q.explanation!),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _next, child: Text(_index + 1 == _questions.length ? 'عرض النتيجة' : 'السؤال التالي')),
        ],
      ]),
    );
  }

  Widget _result() {
    final total = _questions.length;
    final percent = total == 0 ? 0 : ((_correct / total) * 100).round();
    return FutureBuilder<void>(
      future: _scoreFuture ??= _persistDiagnosticScore(percent),
      builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('نتيجة التشخيص')),
      body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.insights_outlined, size: 64),
          const SizedBox(height: 18),
          Text('$percent%', style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w800)),
          Text('$_correct من $total إجابات صحيحة'),
          const SizedBox(height: 16),
          const Text('تم تسجيل النتائج، وستظهر نقاط الضعف في نظام المراجعة والخطة التكيفية.'),
          const SizedBox(height: 28),
          FilledButton(onPressed: () => context.go(AppRoutes.dashboard), child: const Text('العودة للوحة')),
        ],
      ))),
    ));
  }

  Future<void> _persistDiagnosticScore(int score) async {
    final prefs = await SharedPreferences.getInstance();
    final branch = prefs.getString('onboarding_branch');
    if (branch == null) return;
    await prefs.setInt(branchScopedLevelScoreKey(branch), score);
    await prefs.setString('branch_level_score_branch', branch);
  }
}
