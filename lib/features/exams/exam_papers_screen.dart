import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import 'exam_paper_repository.dart';
import 'exam_attempt_repository.dart';
import '../mistakes/mistakes_repository.dart';
import '../../core/services/branch_scoped_repositories.dart';

class ExamPapersScreen extends ConsumerWidget {
  const ExamPapersScreen({super.key, this.subjectId});

  final int? subjectId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final papers = ref.watch(branchExamPapersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('الدورات والنماذج')),
      body: papers.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذر تحميل الامتحانات\n$e')),
        data: (items) {
          final filtered = subjectId == null
              ? items
              : items.where((paper) => paper.subjectId == subjectId).toList();
          return filtered.isEmpty
              ? const Center(child: Text('لا توجد أوراق امتحانية مستوردة بعد.'))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final paper = filtered[index];
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.assignment_rounded),
                        ),
                        title: Text(paper.title),
                        subtitle: Text(
                          '${paper.year} • ${paper.branch} • ${paper.session}',
                        ),
                        trailing: const Icon(Icons.play_circle_outline),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => _ExamSessionScreen(paper: paper),
                          ),
                        ),
                      ),
                    );
                  },
                );
        },
      ),
    );
  }
}

class _ExamSessionScreen extends ConsumerStatefulWidget {
  final ExamPaper paper;
  const _ExamSessionScreen({required this.paper});
  @override
  ConsumerState<_ExamSessionScreen> createState() => _ExamSessionScreenState();
}

class _ExamSessionScreenState extends ConsumerState<_ExamSessionScreen> {
  Timer? _timer;
  int _remaining = 0;
  int _current = 0;
  final Map<int, bool> _results = {};
  final Set<int> _revealed = {};
  int? _attemptId;
  DateTime? _startedAt;
  bool _finished = false;
  bool _initializing = true;
  bool _savingAnswer = false;

  int get _durationSeconds =>
      ((widget.paper.durationMinutes ?? 180).clamp(1, 1440)) * 60;

  @override
  void initState() {
    super.initState();
    _remaining = _durationSeconds;
    unawaited(_initializeAttempt());
  }

  Future<void> _initializeAttempt() async {
    try {
      final repo = ref.read(examAttemptRepositoryProvider);
      final paperQuestions = await repo.db.select(repo.db.examQuestions).get();
      final items = paperQuestions
          .where((q) => q.paperId == widget.paper.id)
          .toList(growable: false);
      if (items.isEmpty) {
        if (mounted) setState(() => _initializing = false);
        return;
      }

      final active = await repo.findActive(paperId: widget.paper.id);
      if (active != null) {
        final answers = await repo.watchAnswers(active.id).first;
        _results
          ..clear()
          ..addEntries(
            answers.map(
              (answer) => MapEntry(answer.questionId, answer.correct),
            ),
          );

        final elapsed = DateTime.now().difference(active.startedAt).inSeconds;
        final remaining = (_durationSeconds - elapsed).clamp(
          0,
          _durationSeconds,
        );
        final firstUnanswered = items.indexWhere(
          (question) => !_results.containsKey(question.id),
        );
        if (remaining == 0) {
          await repo.finish(active.id, durationSeconds: elapsed);
          if (mounted) {
            setState(() {
              _attemptId = active.id;
              _startedAt = active.startedAt;
              _remaining = 0;
              _initializing = false;
              _finished = true;
            });
            await _showResult(items);
          }
          return;
        }

        if (mounted) {
          setState(() {
            _attemptId = active.id;
            _startedAt = active.startedAt;
            _remaining = remaining;
            _current = firstUnanswered < 0 ? 0 : firstUnanswered;
            _initializing = false;
          });
          _startTimer();
        }
        return;
      }

      final id = await repo.start(
        paperId: widget.paper.id,
        title: widget.paper.title,
        totalQuestions: items.length,
      );
      if (mounted && !_finished) {
        setState(() {
          _attemptId = id;
          _startedAt = DateTime.now();
          _remaining = _durationSeconds;
          _initializing = false;
        });
        _startTimer();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _initializing = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('تعذر بدء المحاولة: $error')));
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (_remaining <= 0 || _finished) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _finished) return;
      if (_remaining <= 1) {
        _timer?.cancel();
        setState(() => _remaining = 0);
        unawaited(_finishCurrent());
        return;
      }
      setState(() => _remaining--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _clock() {
    final m = _remaining ~/ 60;
    final s = _remaining % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final questions = ref
        .read(examPaperRepositoryProvider)
        .watchQuestions(widget.paper.id);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.paper.title),
        actions: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Center(child: Text(_clock())),
          ),
        ],
      ),
      body: StreamBuilder<List<ExamQuestion>>(
        stream: questions,
        builder: (context, snapshot) {
          final items = snapshot.data ?? const <ExamQuestion>[];
          if (snapshot.hasError) {
            return Center(child: Text('تعذر تحميل الأسئلة: ${snapshot.error}'));
          }
          if (_initializing) {
            return const Center(child: CircularProgressIndicator());
          }
          if (items.isEmpty) {
            return const Center(
              child: Text('هذه الورقة لا تحتوي أسئلة مستوردة بعد.'),
            );
          }
          final q = items[_current.clamp(0, items.length - 1).toInt()];
          final hasResult = _results.containsKey(q.id);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('السؤال ${_current + 1} من ${items.length}'),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    q.content,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_revealed.contains(q.id))
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'الحل',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(q.answer ?? 'لا يوجد حل مستورد لهذا السؤال.'),
                        if (q.rubric != null) ...[
                          const SizedBox(height: 8),
                          Text('سلم التصحيح: ${q.rubric!}'),
                        ],
                      ],
                    ),
                  ),
                ),
              FilledButton(
                onPressed: _finished
                    ? null
                    : () => setState(() => _revealed.add(q.id)),
                child: Text(
                  _revealed.contains(q.id) ? 'الحل ظاهر' : 'كشف الحل',
                ),
              ),
              if (_revealed.contains(q.id))
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: _finished || _savingAnswer || hasResult
                          ? null
                          : () => _setAnswer(q, false),
                      child: Text(
                        hasResult && _results[q.id] == false
                            ? 'تم تسجيل: خاطئة'
                            : 'إجابتي خاطئة',
                      ),
                    ),
                    FilledButton(
                      onPressed: _finished || _savingAnswer || hasResult
                          ? null
                          : () => _setAnswer(q, true),
                      child: Text(
                        hasResult && _results[q.id] == true
                            ? 'تم تسجيل: صحيحة'
                            : 'إجابتي صحيحة',
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _current > 0 && !_finished
                          ? () => setState(() => _current--)
                          : null,
                      child: const Text('السابق'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: _finished
                          ? null
                          : _current < items.length - 1
                          ? () => setState(() => _current++)
                          : () => _finish(items),
                      child: Text(
                        _current < items.length - 1 ? 'التالي' : 'إنهاء',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _setAnswer(ExamQuestion question, bool correct) async {
    final questionId = question.id;
    if (_attemptId == null || _finished || _savingAnswer) return;
    setState(() => _savingAnswer = true);
    try {
      final saved = await ref
          .read(examAttemptRepositoryProvider)
          .addAnswer(
            attemptId: _attemptId!,
            questionId: questionId,
            correct: correct,
          );
      if (!saved) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذر حفظ الإجابة. حاول مرة أخرى.')),
          );
        }
        return;
      }
      await ref
          .read(mistakesActionsProvider)
          .recordExamQuestionOutcome(
            question: question,
            paperId: widget.paper.id,
            subjectId: widget.paper.subjectId,
            correct: correct,
          );
      if (mounted) {
        setState(() => _results[questionId] = correct);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('تعذر حفظ الإجابة: $error')));
      }
    } finally {
      if (mounted) setState(() => _savingAnswer = false);
    }
  }

  Future<void> _finishCurrent() async {
    if (_finished) return;
    final items = await ref
        .read(examPaperRepositoryProvider)
        .watchQuestions(widget.paper.id)
        .first;
    if (items.isNotEmpty) await _finish(items);
  }

  Future<void> _finish(List<ExamQuestion> items) async {
    if (_finished || _attemptId == null) return;
    _finished = true;
    _timer?.cancel();

    final elapsed = DateTime.now()
        .difference(_startedAt ?? DateTime.now())
        .inSeconds
        .clamp(0, _durationSeconds);

    try {
      await ref
          .read(examAttemptRepositoryProvider)
          .finish(_attemptId!, durationSeconds: elapsed);
      await _showResult(items);
    } catch (error) {
      _finished = false;
      if (mounted) {
        final elapsedNow = DateTime.now()
            .difference(_startedAt ?? DateTime.now())
            .inSeconds
            .clamp(0, _durationSeconds);
        setState(() => _remaining = _durationSeconds - elapsedNow);
        _startTimer();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('تعذر إنهاء الامتحان: $error')));
      }
    }
  }

  Future<void> _showResult(List<ExamQuestion> items) async {
    final answers = await ref
        .read(examAttemptRepositoryProvider)
        .watchAnswers(_attemptId!)
        .first;
    final answered = answers.length.clamp(0, items.length);
    final correct = answers
        .where((answer) => answer.correct)
        .length
        .clamp(0, answered);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('نتيجة المحاكاة'),
        content: Text(
          'أجبت عن $answered من ${items.length} أسئلة. الصحيح: $correct.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('تم'),
          ),
        ],
      ),
    );
  }
}
