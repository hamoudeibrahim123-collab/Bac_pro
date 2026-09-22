import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../mistakes/mistakes_repository.dart';
import 'questions_repository.dart';

class QuestionsScreen extends ConsumerStatefulWidget {
  const QuestionsScreen({super.key});
  @override
  ConsumerState<QuestionsScreen> createState() => _QuestionsScreenState();
}

class _QuestionsScreenState extends ConsumerState<QuestionsScreen> {
  int _index = 0;
  bool _showAnswer = false;
  void _next(int length) {
    if (length == 0) return;
    setState(() {
      _index = (_index + 1) % length;
      _showAnswer = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final questions = ref.watch(questionsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('بنك الأسئلة')),
      body: questions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذر تحميل الأسئلة: $e')),
        data: (items) {
          if (items.isEmpty)
            return const Center(
              child: Text('البنك فارغ — ولّد أسئلة من الذكاء المحلي.'),
            );
          final q = items[_index % items.length];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('سؤال ${(_index % items.length) + 1} من ${items.length}'),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    q.question,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text('الصعوبة: ${q.difficulty}/3'),
              const SizedBox(height: 16),
              if (_showAnswer)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'الإجابة الصحيحة',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(q.answer),
                        if (q.explanation != null &&
                            q.explanation!.trim().isNotEmpty) ...[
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
              FilledButton(
                onPressed: () => setState(() => _showAnswer = true),
                child: Text(_showAnswer ? 'الإجابة ظاهرة' : 'إظهار الإجابة'),
              ),
              if (_showAnswer)
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.close),
                      label: const Text('أخطأت'),
                      onPressed: () async {
                        await ref
                            .read(mistakesActionsProvider)
                            .add(
                              questionId: q.id,
                              subjectId: q.subjectId,
                              lessonId: q.lessonId,
                              category: 'understanding',
                              note: 'خطأ أثناء حل السؤال: ${q.question}',
                            );
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('تم تسجيل الخطأ للمراجعة.'),
                            ),
                          );
                          _next(items.length);
                        }
                      },
                    ),
                    FilledButton.icon(
                      icon: const Icon(Icons.check),
                      label: const Text('عرفتها'),
                      onPressed: () => _next(items.length),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => _next(items.length),
                child: const Text('السؤال التالي'),
              ),
            ],
          );
        },
      ),
    );
  }
}
