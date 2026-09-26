import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_repositories.dart';
import '../mistakes/mistakes_repository.dart';
import 'question_editor.dart';
import 'questions_repository.dart';

class QuestionsScreen extends ConsumerStatefulWidget {
  const QuestionsScreen({super.key, this.initialSubjectId});
  final int? initialSubjectId;
  @override
  ConsumerState<QuestionsScreen> createState() => _QuestionsScreenState();
}

class _QuestionsScreenState extends ConsumerState<QuestionsScreen> {
  int _index = 0;
  @override
  void initState() {
    super.initState();
    _subjectId = widget.initialSubjectId;
  }

  int? _subjectId;
  int? _lessonId;
  int? _difficulty;
  int? _selectedOption;
  bool _showAnswer = false;
  bool _graded = false;
  bool _savingOutcome = false;
  DateTime _questionStartedAt = DateTime.now();

  List<String> _options(String? raw) {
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

  void _resetQuestion() {
    setState(() {
      _selectedOption = null;
      _showAnswer = false;
      _graded = false;
      _savingOutcome = false;
      _questionStartedAt = DateTime.now();
    });
  }

  void _next(int length) {
    if (length == 0) return;
    setState(() {
      _index = (_index + 1) % length;
      _selectedOption = null;
      _showAnswer = false;
      _graded = false;
      _savingOutcome = false;
      _questionStartedAt = DateTime.now();
    });
  }

  Future<void> _recordOutcome(Question q, bool correct) async {
    if (_savingOutcome) return;
    setState(() => _savingOutcome = true);
    try {
      final responseTime = DateTime.now()
          .difference(_questionStartedAt)
          .inSeconds
          .clamp(0, 3600);
      await ref
          .read(mistakesActionsProvider)
          .recordQuestionOutcome(
            question: q,
            correct: correct,
            responseTimeSeconds: responseTime,
          );
    } finally {
      if (mounted) setState(() => _savingOutcome = false);
    }
  }

  Future<void> _createQuestion(BuildContext context) async {
    final result = await showQuestionEditor(context, ref);
    if (result == null || !mounted) return;
    await ref
        .read(questionsActionsProvider)
        .add(
          subjectId: result.subjectId,
          lessonId: result.lessonId,
          question: result.question,
          answer: result.answer,
          explanation: result.explanation,
          source: result.source,
          optionsJson: result.optionsJson,
          difficulty: result.difficulty,
        );
    if (mounted) _resetQuestion();
  }

  Future<void> _editQuestion(BuildContext context, Question question) async {
    final result = await showQuestionEditor(context, ref, initial: question);
    if (result == null || !mounted) return;
    await ref
        .read(questionsActionsProvider)
        .update(
          id: question.id,
          subjectId: result.subjectId,
          lessonId: result.lessonId,
          question: result.question,
          answer: result.answer,
          explanation: result.explanation,
          source: result.source,
          optionsJson: result.optionsJson,
          difficulty: result.difficulty,
        );
    if (mounted) _resetQuestion();
  }

  Future<void> _deleteQuestion(BuildContext context, Question question) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف السؤال؟'),
        content: const Text('سيُحذف السؤال وسجل الخطأ والمراجعات المرتبطة به.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(questionsActionsProvider).delete(question.id);
    if (mounted) _resetQuestion();
  }

  @override
  Widget build(BuildContext context) {
    final questions = ref.watch(questionsProvider);
    final subjects = ref.watch(subjectsProvider).value ?? const <Subject>[];
    final lessons = ref.watch(lessonsProvider).value ?? const <Lesson>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('بنك الأسئلة'),
        actions: [
          IconButton(
            tooltip: 'إضافة سؤال',
            onPressed: () => _createQuestion(context),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createQuestion(context),
        icon: const Icon(Icons.add),
        label: const Text('سؤال جديد'),
      ),
      body: questions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            Center(child: Text('تعذر تحميل الأسئلة: ' + e.toString())),
        data: (items) {
          final filtered = items.where((q) {
            if (_subjectId != null && q.subjectId != _subjectId) return false;
            if (_lessonId != null && q.lessonId != _lessonId) return false;
            if (_difficulty != null && q.difficulty != _difficulty)
              return false;
            return true;
          }).toList();

          if (_index >= filtered.length && filtered.isNotEmpty) _index = 0;

          final availableLessons = lessons
              .where((l) => l.subjectId == _subjectId)
              .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int?>(
                              initialValue: _subjectId,
                              decoration: const InputDecoration(
                                labelText: 'المادة',
                              ),
                              items: [
                                const DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text('كل المواد'),
                                ),
                                ...subjects.map(
                                  (s) => DropdownMenuItem<int?>(
                                    value: s.id,
                                    child: Text(s.name),
                                  ),
                                ),
                              ],
                              onChanged: (value) => setState(() {
                                _subjectId = value;
                                _lessonId = null;
                                _index = 0;
                                _resetQuestion();
                              }),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<int?>(
                              initialValue: _lessonId,
                              decoration: const InputDecoration(
                                labelText: 'الدرس',
                              ),
                              items: [
                                const DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text('كل الدروس'),
                                ),
                                ...availableLessons.map(
                                  (l) => DropdownMenuItem<int?>(
                                    value: l.id,
                                    child: Text(l.title),
                                  ),
                                ),
                              ],
                              onChanged: (value) => setState(() {
                                _lessonId = value;
                                _index = 0;
                                _resetQuestion();
                              }),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<int?>(
                        initialValue: _difficulty,
                        decoration: const InputDecoration(labelText: 'الصعوبة'),
                        items: const [
                          DropdownMenuItem<int?>(
                            value: null,
                            child: Text('كل المستويات'),
                          ),
                          DropdownMenuItem<int?>(value: 1, child: Text('سهل')),
                          DropdownMenuItem<int?>(
                            value: 2,
                            child: Text('متوسط'),
                          ),
                          DropdownMenuItem<int?>(value: 3, child: Text('صعب')),
                        ],
                        onChanged: (value) => setState(() {
                          _difficulty = value;
                          _index = 0;
                          _resetQuestion();
                        }),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const Icon(Icons.quiz_outlined, size: 46),
                        const SizedBox(height: 10),
                        const Text(
                          'لا توجد أسئلة بهذه الفلاتر.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => _createQuestion(context),
                          icon: const Icon(Icons.add),
                          label: const Text('إضافة سؤال'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                _QuestionCard(
                  question: filtered[_index],
                  number: _index + 1,
                  total: filtered.length,
                  options: _options(filtered[_index].optionsJson),
                  selectedOption: _selectedOption,
                  showAnswer: _showAnswer,
                  graded: _graded,
                  saving: _savingOutcome,
                  onSelect: (value) => setState(() => _selectedOption = value),
                  onCheck: () async {
                    final question = filtered[_index];
                    final options = _options(question.optionsJson);
                    final correctIndex = options.indexWhere(
                      (option) => option.trim() == question.answer.trim(),
                    );
                    final correct =
                        _selectedOption != null &&
                        _selectedOption == correctIndex;
                    setState(() {
                      _graded = true;
                      _showAnswer = true;
                    });
                    await _recordOutcome(question, correct);
                  },
                  onReveal: () => setState(() => _showAnswer = true),
                  onSelfAssess: (correct) async {
                    final question = filtered[_index];
                    setState(() => _showAnswer = true);
                    await _recordOutcome(question, correct);
                    if (!mounted) return;
                    _next(filtered.length);
                  },
                  onNext: () => _next(filtered.length),
                  onEdit: () => _editQuestion(context, filtered[_index]),
                  onDelete: () => _deleteQuestion(context, filtered[_index]),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.question,
    required this.number,
    required this.total,
    required this.options,
    required this.selectedOption,
    required this.showAnswer,
    required this.graded,
    required this.saving,
    required this.onSelect,
    required this.onCheck,
    required this.onReveal,
    required this.onSelfAssess,
    required this.onNext,
    required this.onEdit,
    required this.onDelete,
  });

  final Question question;
  final int number;
  final int total;
  final List<String> options;
  final int? selectedOption;
  final bool showAnswer;
  final bool graded;
  final bool saving;
  final ValueChanged<int?> onSelect;
  final Future<void> Function() onCheck;
  final VoidCallback onReveal;
  final Future<void> Function(bool correct) onSelfAssess;
  final VoidCallback onNext;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final correctIndex = options.indexWhere(
      (option) => option.trim() == question.answer.trim(),
    );
    final isCorrect =
        graded && selectedOption != null && selectedOption == correctIndex;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'سؤال ' + number.toString() + ' من ' + total.toString(),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Chip(
                  label: Text(
                    'الصعوبة ' + question.difficulty.toString() + '/3',
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') onEdit();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('تعديل')),
                    PopupMenuItem(value: 'delete', child: Text('حذف')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              question.question,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700, height: 1.5),
            ),
            const SizedBox(height: 14),
            if (options.isNotEmpty) ...[
              ...List.generate(
                options.length,
                (i) => RadioListTile<int>(
                  value: i,
                  groupValue: selectedOption,
                  onChanged: graded || saving ? null : onSelect,
                  title: Text(options[i]),
                  secondary: graded
                      ? Icon(
                          i == correctIndex
                              ? Icons.check_circle
                              : i == selectedOption
                              ? Icons.cancel
                              : Icons.radio_button_unchecked,
                        )
                      : null,
                ),
              ),
              FilledButton(
                onPressed: selectedOption == null || graded || saving
                    ? null
                    : onCheck,
                child: Text(saving ? 'جاري الحفظ...' : 'تحقق من الإجابة'),
              ),
            ] else ...[
              OutlinedButton(
                onPressed: showAnswer ? null : onReveal,
                child: Text(showAnswer ? 'الإجابة ظاهرة' : 'إظهار الإجابة'),
              ),
              if (showAnswer)
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: saving ? null : () => onSelfAssess(false),
                      icon: const Icon(Icons.close),
                      label: const Text('أخطأت'),
                    ),
                    FilledButton.icon(
                      onPressed: saving ? null : () => onSelfAssess(true),
                      icon: const Icon(Icons.check),
                      label: const Text('عرفتها'),
                    ),
                  ],
                ),
            ],
            if (showAnswer) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      graded
                          ? (isCorrect ? 'إجابة صحيحة ✅' : 'إجابة خاطئة')
                          : 'الإجابة الصحيحة',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(question.answer),
                    if (question.explanation?.trim().isNotEmpty == true) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'الشرح',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(question.explanation!),
                    ],
                    if (question.source?.trim().isNotEmpty == true) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'المصدر',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(question.source!),
                    ],
                  ],
                ),
              ),
              if (options.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: FilledButton.tonal(
                    onPressed: saving ? null : onNext,
                    child: const Text('السؤال التالي'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
