import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'questions_repository.dart';

class QuestionsScreen extends ConsumerWidget {
  const QuestionsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final questions = ref.watch(questionsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('بنك الأسئلة')),
      body: questions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            Center(child: Text('تعذر تحميل الأسئلة: ' + e.toString())),
        data: (items) => items.isEmpty
            ? const Center(
                child: Text('البنك فارغ — الذكاء المحلي سيغذيه تلقائياً.'),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                itemBuilder: (_, i) => Card(
                  child: ExpansionTile(
                    title: Text(items[i].question),
                    subtitle: Text(
                      'الصعوبة: ' + items[i].difficulty.toString() + '/5',
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(items[i].answer),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
