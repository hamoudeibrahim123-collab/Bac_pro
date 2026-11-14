import 'dart:convert';

import 'package:flutter/material.dart';

import '../../database/app_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../mistakes/mistakes_repository.dart';
import '../../core/services/branch_scoped_repositories.dart';
import 'questions_repository.dart';

class QuestionsScreen extends ConsumerStatefulWidget {
  const QuestionsScreen({super.key});

  @override
  ConsumerState<QuestionsScreen> createState() => _QuestionsScreenState();
}

class _QuestionsScreenState extends ConsumerState<QuestionsScreen> {
  int _index = 0;
  int? _selectedOption;
  bool _showAnswer = false;
  bool _graded = false;
  bool _mistakeSaved = false;
  DateTime _questionStartedAt = DateTime.now();
  Future<void>? _outcomeWrite;

  void _next(int length) {
    if (length == 0) return;
    setState(() {
      _index = (_index + 1) % length;
      _selectedOption = null;
      _showAnswer = false;
      _graded = false;
      _mistakeSaved = false;
      _questionStartedAt = DateTime.now();
    });
  }

  List<String> _options(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return const [];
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

  Future<void> _recordOutcome(
    Question q, {
    required bool correct,
  }) {
    if (_mistakeSaved) return Future<void>.value();
    final pending = _outcomeWrite;
    if (pending != null) return pending;

    final write = _persistOutcome(q, correct: correct);
    _outcomeWrite = write;
    return write.whenComplete(() {
      if (identical(_outcomeWrite, write)) _outcomeWrite = null;
    });
  }

  Future<void> _persistOutcome(
    Question q, {
    required bool correct,
  }) async {
    try {
      await ref.read(mistakesActionsProvider).recordQuestionOutcome(
            question: q,
            correct: correct,
            source: 'practice',
            responseTimeSeconds: DateTime.now()
                .difference(_questionStartedAt)
                .inSeconds
                .clamp(0, 86400),
          );
      _mistakeSaved = true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تسجيل نتيجة السؤال: $error')),
        );
      }
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final questions = ref.watch(branchQuestionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('بنك الأسئلة')),
      body: questions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذر تحميل الأسئلة: ' + e.toString())),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Text('البنك فارغ — ولّد أسئلة من المختبر الذكي.'),
            );
          }

          final q = items[_index % items.length];
          final options = _options(q.optionsJson);
          final correctIndex = options.indexWhere(
            (option) => option.trim() == q.answer.trim(),
          );
          final isCorrect =
              _graded && _selectedOption != null && _selectedOption == correctIndex;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'سؤال ' +
                          (_index % items.length + 1).toString() +
                          ' من ' +
                          items.length.toString(),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Chip(label: Text('الصعوبة ' + q.difficulty.toString() + '/3')),
                ],
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    q.question,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (options.isNotEmpty) ...[
                ...List.generate(
                  options.length,
                  (i) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: RadioListTile<int>(
                      value: i,
                      groupValue: _selectedOption,
                      onChanged: _graded
                          ? null
                          : (value) {
                              setState(() => _selectedOption = value);
                            },
                      title: Text(options[i]),
                      secondary: _graded
                          ? Icon(
                              i == correctIndex
                                  ? Icons.check_circle
                                  : i == _selectedOption
                                      ? Icons.cancel
                                      : Icons.radio_button_unchecked,
                              color: i == correctIndex
                                  ? Colors.green
                                  : i == _selectedOption
                                      ? Theme.of(context).colorScheme.error
                                      : null,
                            )
                          : null,
                    ),
                  ),
                ),
                FilledButton(
                  onPressed: _selectedOption == null || _graded
                      ? null
                      : () async {
                          final correct = _selectedOption == correctIndex;
                          try {
                            await _recordOutcome(q, correct: correct);
                            if (!mounted) return;
                            setState(() {
                              _graded = true;
                              _showAnswer = true;
                            });
                          } catch (_) {
                            // Keep the question retryable when persistence fails.
                          }
                        },
                  child: const Text('تحقق من الإجابة'),
                ),
              ] else ...[
                FilledButton(
                  onPressed: () => setState(() => _showAnswer = true),
                  child: Text(
                    _showAnswer ? 'الإجابة ظاهرة' : 'إظهار الإجابة',
                  ),
                ),
                if (_showAnswer)
                  _SelfAssessment(
                    onCorrect: () async {
                      try {
                        await _recordOutcome(q, correct: true);
                        if (!mounted) return;
                        _next(items.length);
                      } catch (_) {
                        // Keep the question available when persistence fails.
                      }
                    },
                    onWrong: () async {
                      await _recordOutcome(q, correct: false);
                      if (!mounted) return;
                      _next(items.length);
                    },
                  ),
              ],
              if (_showAnswer) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _graded
                              ? (isCorrect ? 'إجابة صحيحة ✅' : 'إجابة خاطئة')
                              : 'الإجابة الصحيحة',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _graded
                                ? (isCorrect
                                    ? Colors.green
                                    : Theme.of(context).colorScheme.error)
                                : null,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(q.answer),
                        if (q.explanation != null &&
                            q.explanation!.trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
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
                if (options.isNotEmpty)
                  FilledButton.tonal(
                    onPressed: () => _next(items.length),
                    child: const Text('السؤال التالي'),
                  ),
              ] else if (options.isEmpty)
                const SizedBox(height: 4),
              if (options.isEmpty)
                OutlinedButton(
                  onPressed: () => _next(items.length),
                  child: const Text('تخطي السؤال'),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SelfAssessment extends StatelessWidget {
  const _SelfAssessment({
    required this.onCorrect,
    required this.onWrong,
  });

  final Future<void> Function() onCorrect;
  final Future<void> Function() onWrong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.close),
            label: const Text('أخطأت'),
            onPressed: onWrong,
          ),
          FilledButton.icon(
            icon: const Icon(Icons.check),
            label: const Text('عرفتها'),
            onPressed: onCorrect,
          ),
        ],
      ),
    );
  }
}
