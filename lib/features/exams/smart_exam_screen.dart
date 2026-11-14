import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../core/services/branch_scoped_repositories.dart';
import '../questions/questions_repository.dart';
import 'exam_attempt_repository.dart';
import '../../database/database_provider.dart';
import 'exam_engine_service.dart';
import '../../core/services/ai/adaptive_exam_generation_service.dart';
import 'exam_paper_repository.dart';
import '../mistakes/mistakes_repository.dart';


class SmartExamScreen extends ConsumerStatefulWidget {
  const SmartExamScreen({super.key});

  @override
  ConsumerState<SmartExamScreen> createState() => _SmartExamScreenState();
}

class _SmartExamScreenState extends ConsumerState<SmartExamScreen> {
  int count = 10;
  ExamBlueprint get _blueprint => const AdaptiveExamGenerationService().blueprint(
        questionCount: 10,
        priorityQuestions: 4,
        availableMinutes: 30,
      );
  List<Question> selected = const [];
  List<int> examQuestionIds = const [];
  int current = 0;
  int correct = 0;
  int answeredCount = 0;
  int? selectedOption;
  bool showAnswer = false;
  bool graded = false;
  bool started = false;
  bool finished = false;
  int? attemptId;
  DateTime? startedAt;
  Timer? _timer;
  Duration _remaining = const Duration(minutes: 30);
  static const examDuration = Duration(minutes: 30);
  final Set<int> answered = <int>{};
  bool loading = false;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreActiveAttempt());
  }

  Future<void> _restoreActiveAttempt() async {
    final repo = ref.read(examAttemptRepositoryProvider);
    final attempt = await repo.findActiveSmart();
    if (!mounted || attempt == null || attempt.paperId == null) return;
    final examRepo = ref.read(examPaperRepositoryProvider);
    final examQuestions = await examRepo.getQuestions(attempt.paperId!);
    final sourceIds = examQuestions.map((q) => q.sourceQuestionId).whereType<int>().toList();
    if (sourceIds.length != examQuestions.length || sourceIds.isEmpty) return;
    final db = ref.read(databaseProvider);
    final sourceQuestions = await (db.select(db.questions)..where((t) => t.id.isIn(sourceIds))).get();
    final byId = {for (final q in sourceQuestions) q.id: q};
    final ordered = <Question>[];
    final orderedExamIds = <int>[];
    for (final eq in examQuestions) {
      final source = eq.sourceQuestionId == null ? null : byId[eq.sourceQuestionId!];
      if (source == null) return;
      ordered.add(source);
      orderedExamIds.add(eq.id);
    }
    final answers = await repo.watchAnswers(attempt.id).first;
    final answeredIds = <int>{};
    var correctCount = 0;
    for (final answer in answers) {
      final eq = examQuestions.where((q) => q.id == answer.questionId).firstOrNull;
      final sourceId = eq?.sourceQuestionId;
      if (sourceId != null) {
        answeredIds.add(sourceId);
        if (answer.correct) correctCount++;
      }
    }
    final firstUnanswered = ordered.indexWhere((q) => !answeredIds.contains(q.id));
    if (!mounted) return;
    setState(() {
      selected = ordered;
      examQuestionIds = orderedExamIds;
      current = firstUnanswered < 0 ? 0 : firstUnanswered;
      correct = correctCount;
      answeredCount = answeredIds.length;
      answered..clear()..addAll(answeredIds);
      attemptId = attempt.id;
      startedAt = attempt.startedAt;
      started = true;
      finished = false;
    });
    final elapsed = DateTime.now()
        .difference(attempt.startedAt)
        .inSeconds
        .clamp(0, examDuration.inSeconds);
    _remaining = Duration(seconds: examDuration.inSeconds - elapsed);
    _startTimer(reset: false);
  }

  List<String> _options(Question q) {
    final raw = q.optionsJson;
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final value = jsonDecode(raw);
      if (value is! List) return const [];
      return value
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  int _correctIndex(Question q, List<String> options) {
    final answer = q.answer.trim();
    final direct = options.indexWhere((o) => o == answer);
    if (direct >= 0) return direct;
    final normalized = answer.toUpperCase();
    if (normalized.length == 1) {
      final code = normalized.codeUnitAt(0) - 65;
      if (code >= 0 && code < options.length) return code;
    }
    return -1;
  }

  Future<void> generate(List<Question> all) async {
    if (loading || all.isEmpty) return;

    // Never create a second active smart attempt if one already exists.
    // This protects against rapid taps and against the restore operation
    // racing with the start action after app launch.
    final active = await ref.read(examAttemptRepositoryProvider).findActiveSmart();
    if (active != null) {
      await _restoreActiveAttempt();
      return;
    }

    final target = ExamEngineService.clampQuestionCount(count, all.length);
    if (target == 0) return;

    setState(() => loading = true);
    try {
      final db = ref.read(databaseProvider);
      final openMistakes = await (db.select(db.mistakes)
            ..where((t) => t.mastery.isSmallerThanValue(80)))
          .get();
      final priorityQuestionIds = openMistakes
          .map((mistake) => mistake.questionId)
          .whereType<int>()
          .toSet();

      final chosen = ExamEngineService.selectAdaptiveWithBlueprint(
        all,
        blueprint: _blueprint,
        seed: DateTime.now().millisecondsSinceEpoch,
        priorityQuestionIds: priorityQuestionIds,
      ).take(target).toList(growable: false);
      if (chosen.isEmpty) return;

      final repo = ref.read(examPaperRepositoryProvider);
      final created = await repo.createPaperWithAttempt(
        paper: ExamPapersCompanion.insert(
          year: DateTime.now().year,
          branch: 'smart',
          subjectId: const Value(null),
          session: 'adaptive',
          examType: const Value('smart'),
          title: 'امتحان ذكي',
          durationMinutes: const Value(30),
        ),
        attemptTitle: 'امتحان ذكي',
        questions: [
          for (var i = 0; i < chosen.length; i++)
            (paperId) => ExamQuestionsCompanion.insert(
                  paperId: paperId,
                  sourceQuestionId: Value(chosen[i].id),
                  questionNumber: i + 1,
                  content: chosen[i].question,
                  answer: Value(chosen[i].answer),
                  rubric: Value(chosen[i].explanation),
                  lessonId: Value(chosen[i].lessonId),
                  difficulty: Value(chosen[i].difficulty),
                ),
        ],
      );

      final paperId = created.paperId;
      final id = created.attemptId;
      final examQuestions = await repo.getQuestions(paperId);

      if (!mounted) return;
      setState(() {
        selected = chosen;
        examQuestionIds = examQuestions.map((q) => q.id).toList();
        current = 0;
        correct = 0;
        answeredCount = 0;
        answered.clear();
        selectedOption = null;
        showAnswer = false;
        graded = false;
        started = true;
        finished = false;
        attemptId = id;
        startedAt = DateTime.now();
      });
      _startTimer();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر بدء الامتحان: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _submitAnswer(Question q, bool isCorrect) async {
    if (graded || answered.contains(q.id) || attemptId == null) return;
    if (current >= examQuestionIds.length) return;

    try {
      final saved = await ref.read(examAttemptRepositoryProvider).addAnswer(
        attemptId: attemptId!,
        questionId: examQuestionIds[current],
        correct: isCorrect,
      );
      if (!saved) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذر حفظ الإجابة. لم يتم احتسابها.')),
          );
        }
        return;
      }

      await ref.read(mistakesActionsProvider).recordQuestionOutcome(
        question: q,
        correct: isCorrect,
        source: 'smart_exam',
      );

      if (!mounted) return;
      setState(() {
        graded = true;
        showAnswer = true;
        answered.add(q.id);
        answeredCount++;
        if (isCorrect) correct++;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ نتيجة السؤال: $error')),
        );
      }
    }
  }

  Future<void> _nextOrFinish() async {
    if (current < selected.length - 1) {
      setState(() {
        current++;
        selectedOption = null;
        showAnswer = false;
        graded = false;
      });
    } else {
      await _finish();
    }
  }

  Future<void> _finish({bool timeout = false}) async {
    if (finished || selected.isEmpty || attemptId == null) return;
    finished = true;
    _timer?.cancel();
    _timer = null;

    final localAttemptId = attemptId!;
    final elapsed = DateTime.now()
        .difference(startedAt ?? DateTime.now())
        .inSeconds
        .clamp(0, examDuration.inSeconds);

    try {
      final changed = await ref.read(examAttemptRepositoryProvider).finish(
        localAttemptId,
        durationSeconds: elapsed,
      );
      final answers = await ref
          .read(examAttemptRepositoryProvider)
          .watchAnswers(localAttemptId)
          .first;
      if (changed == 0 && answers.isEmpty) {
        throw StateError('تعذر تثبيت نتيجة الامتحان.');
      }
      final finalAnswered = answers.length.clamp(0, selected.length);
      final finalCorrect =
          answers.where((answer) => answer.correct).length.clamp(0, finalAnswered);

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: Text(timeout ? 'انتهى وقت الامتحان' : 'نتيجة الامتحان الذكي'),
          content: Text(
            'النتيجة: ' + finalCorrect.toString() + ' / ' + selected.length.toString() +
            '\nالإجابات المصححة: ' + finalAnswered.toString() +
            '\nالوقت: ' + (elapsed ~/ 60).toString() + 'د ' + (elapsed % 60).toString() + 'ث',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('تم'),
            ),
          ],
        ),
      );

      if (mounted) {
        setState(() {
          started = false;
          finished = false;
          attemptId = null;
          startedAt = null;
          selected = const [];
          examQuestionIds = const [];
          answered.clear();
        });
      }
    } catch (error) {
      finished = false;
      if (mounted) {
        final elapsedNow = DateTime.now()
            .difference(startedAt ?? DateTime.now())
            .inSeconds
            .clamp(0, examDuration.inSeconds);
        setState(() => _remaining = Duration(seconds: examDuration.inSeconds - elapsedNow));
        _startTimer(reset: false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر إنهاء الامتحان: $error')),
        );
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer({bool reset = true}) {
    _timer?.cancel();
    if (reset) _remaining = examDuration;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final started = startedAt;
      if (started == null || finished || !mounted) return;
      final elapsed = DateTime.now().difference(started);
      final remaining = examDuration - elapsed;
      if (remaining <= Duration.zero) {
        _timer?.cancel();
        _timer = null;
        setState(() => _remaining = Duration.zero);
        unawaited(_finish(timeout: true));
        return;
      }
      if (mounted) setState(() => _remaining = remaining);
    });
  }

  String get _remainingLabel {
    final minutes = _remaining.inMinutes;
    final seconds = _remaining.inSeconds % 60;
    return minutes.toString().padLeft(2, '0') + ':' +
        seconds.toString().padLeft(2, '0');
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(branchQuestionsProvider).value ?? const <Question>[];

    return Scaffold(
      appBar: AppBar(title: const Text('الامتحان الذكي')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          if (!started)
            ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'محاكاة ذكية من بنكك الحقيقي',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'الأسئلة تُختار من البنك المحلي، مع أولوية للأسئلة المرتبطة بأخطاء لم تُتقن بعد. تبدأ الإجابة والتصحيح داخل الامتحان نفسه، ولا يوجد توليد وهمي للأسئلة.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text('التوزيع التكيفي: ${_blueprint.priorityQuestions} أولوية • ${_blueprint.easyQuestions} سهل • ${_blueprint.mediumQuestions} متوسط • ${_blueprint.hardQuestions} صعب'),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: count,
                items: [5, 10, 15, 20]
                    .map(
                      (x) => DropdownMenuItem(
                        value: x,
                        child: Text(x.toString() + ' أسئلة'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => count = v ?? 10),
                decoration: const InputDecoration(labelText: 'حجم الامتحان'),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: all.isEmpty ? null : () => generate(all),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  all.isEmpty ? 'أضف أسئلة أولاً' : 'ابدأ الامتحان',
                ),
              ),
            ]
          else if (selected.isNotEmpty)
            ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'السؤال ' +
                          (current + 1).toString() +
                          ' من ' +
                          selected.length.toString(),
                    ),
                  ),
                  Chip(
                    avatar: const Icon(Icons.timer_outlined, size: 18),
                    label: Text(_remainingLabel),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'الصحيح حتى الآن: $correct',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (current + 1) / selected.length,
              ),
              const SizedBox(height: 12),
              finalQuestionCard(context, selected[current]),
            ],
        ],
      ),
    );
  }

  Widget finalQuestionCard(BuildContext context, Question q) {
    final options = _options(q);
    final correctIndex = _correctIndex(q, options);
    final currentCorrect =
        graded && selectedOption != null && selectedOption == correctIndex;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              q.question,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                height: 1.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (options.isNotEmpty && correctIndex >= 0)
          ...List.generate(
            options.length,
            (index) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: RadioListTile<int>(
                value: index,
                groupValue: selectedOption,
                onChanged: graded
                    ? null
                    : (value) => setState(() => selectedOption = value),
                title: Text(options[index]),
                secondary: graded
                    ? Icon(
                        index == correctIndex
                            ? Icons.check_circle
                            : index == selectedOption
                                ? Icons.cancel
                                : Icons.radio_button_unchecked,
                        color: index == correctIndex
                            ? Colors.green
                            : index == selectedOption
                                ? Theme.of(context).colorScheme.error
                                : null,
                      )
                    : null,
              ),
            ),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'هذا السؤال لا يملك خيارات متعددة. أكمل الحل ذهنياً ثم اكشف الإجابة.',
              ),
            ),
          ),
        if (!graded && options.isNotEmpty && correctIndex >= 0)
          FilledButton(
            onPressed: selectedOption == null
                ? null
                : () => _submitAnswer(
                      q,
                      selectedOption == correctIndex,
                    ),
            child: const Text('تحقق من الإجابة'),
          ),
        if (!graded && (options.isEmpty || correctIndex < 0))
          FilledButton(
            onPressed: () => setState(() => showAnswer = true),
            child: const Text('كشف الحل'),
          ),
        if (showAnswer)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (graded)
                    Text(
                      currentCorrect ? 'إجابة صحيحة ✅' : 'إجابة خاطئة',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: currentCorrect
                            ? Colors.green
                            : Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (!graded)
                    const Text(
                      'الحل الصحيح',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  const SizedBox(height: 8),
                  Text(q.answer),
                  if (q.explanation?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'الشرح',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(q.explanation!),
                  ],
                ],
              ),
            ),
          ),
        if (showAnswer)
          FilledButton.tonal(
            onPressed: () async {
              if (!graded) {
                final raw = await _askSelfGrade();
                if (raw == null) return;
                await _submitAnswer(q, raw);
              }
              await _nextOrFinish();
            },
            child: Text(
              current < selected.length - 1 ? 'التالي' : 'إنهاء الامتحان',
            ),
          ),
      ],
    );
  }

  Future<bool?> _askSelfGrade() {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('قيّم إجابتك'),
        content: const Text('هل وصلت للحل الصحيح قبل كشف الإجابة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لا'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('نعم'),
          ),
        ],
      ),
    );
  }
}
