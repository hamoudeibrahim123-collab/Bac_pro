import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import 'exam_paper_repository.dart';
import 'exam_attempt_repository.dart';

class ExamPapersScreen extends ConsumerWidget {
  const ExamPapersScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final papers = ref.watch(examPapersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('الدورات والنماذج')),
      body: papers.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذر تحميل الامتحانات\n$e')),
        data: (items) => items.isEmpty
            ? const Center(child: Text('لا توجد أوراق امتحانية مستوردة بعد.'))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final paper = items[index];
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
              ),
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
  final Set<int> _savedAnswers = {};
  int? _attemptId;
  DateTime? _startedAt;
  bool _finished = false;
  bool _initializing = true;

  @override
  void initState() {
    super.initState();
    _remaining = (widget.paper.durationMinutes ?? 180) * 60;
    unawaited(_initializeAttempt());
  }

  Future<void> _initializeAttempt() async {
    final repo = ref.read(examAttemptRepositoryProvider);
    final questions = await repo.db.select(repo.db.examQuestions).get();
    final paperQuestions = questions.where((q) => q.paperId == widget.paper.id).toList();
    if (paperQuestions.isEmpty) {
      if (mounted) setState(() => _initializing = false);
      return;
    }

    final active = await repo.findActive(paperId: widget.paper.id);
    if (active != null) {
      final answers = await repo.watchAnswers(active.id).first;
      for (final answer in answers) {
        _results[answer.questionId] = answer.correct;
        _savedAnswers.add(answer.questionId);
      }
      if (mounted) {
        setState(() {
          _attemptId = active.id;
          _startedAt = active.startedAt;
          _initializing = false;
        });
        _startTimer();
      }
      return;
    }

    final id = await repo.start(
      paperId: widget.paper.id,
      title: widget.paper.title,
      totalQuestions: paperQuestions.length,
    );
    if (mounted && !_finished) {
      setState(() {
        _attemptId = id;
        _startedAt = DateTime.now();
        _initializing = false;
      });
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    final startedAt = _startedAt;
    if (startedAt == null) return;
    final duration = Duration(seconds: (widget.paper.durationMinutes ?? 180) * 60);

    void tick() {
      if (!mounted || _finished) return;
      final elapsed = DateTime.now().difference(startedAt);
      final remaining = duration - elapsed;
      if (remaining <= Duration.zero) {
        _timer?.cancel();
        _timer = null;
        setState(() => _remaining = 0);
        unawaited(_finishCurrent());
        return;
      }
      setState(() => _remaining = remaining.inSeconds);
    }

    tick();
    if (_remaining <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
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
          if (snapshot.hasError)
            return Center(child: Text('تعذر تحميل الأسئلة: ${snapshot.error}'));
          if (_initializing)
            return const Center(child: CircularProgressIndicator());
          if (items.isEmpty)
            return const Center(
              child: Text('هذه الورقة لا تحتوي أسئلة مستوردة بعد.'),
            );
          final q = items[_current.clamp(0, items.length - 1).toInt()];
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
                onPressed: () => setState(() => _revealed.add(q.id)),
                child: Text(
                  _revealed.contains(q.id) ? 'الحل ظاهر' : 'كشف الحل',
                ),
              ),
              if (_revealed.contains(q.id))
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () { setState(() => _results[q.id] = false); _saveAnswer(q.id, false); },
                      child: const Text('إجابتي خاطئة'),
                    ),
                    FilledButton(
                      onPressed: () { setState(() => _results[q.id] = true); _saveAnswer(q.id, true); },
                      child: const Text('إجابتي صحيحة'),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _current > 0
                          ? () => setState(() => _current--)
                          : null,
                      child: const Text('السابق'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: _current < items.length - 1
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

  Future<void> _saveAnswer(int questionId, bool correct) async {
    if (_attemptId == null || _savedAnswers.contains(questionId)) return;
    final saved = await ref.read(examAttemptRepositoryProvider).addAnswer(
      attemptId: _attemptId!,
      questionId: questionId,
      correct: correct,
    );
    if (!saved) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر حفظ الإجابة.')),
        );
      }
      return;
    }
    _savedAnswers.add(questionId);
  }

  Future<void> _finishCurrent() async {
    final items = await ref.read(examPaperRepositoryProvider).watchQuestions(widget.paper.id).first;
    if (items.isNotEmpty) await _finish(items);
  }

  Future<void> _finish(List<ExamQuestion> items) async {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    final answered = _results.length;
    final correct = _results.values.where((v) => v).length;
    if (_attemptId != null) {
      final elapsed = DateTime.now().difference(_startedAt ?? DateTime.now()).inSeconds;
      await ref.read(examAttemptRepositoryProvider).finish(_attemptId!, durationSeconds: elapsed);
    }
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('نتيجة المحاكاة'),
        content: Text(
          'قيّمت $answered من ${items.length} أسئلة. الصحيح: $correct.',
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
