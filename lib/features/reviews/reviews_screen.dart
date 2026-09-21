import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../flashcards/flashcards_repository.dart';
import '../mistakes/mistakes_repository.dart';

class ReviewsScreen extends ConsumerWidget {
  const ReviewsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(dueFlashcardsProvider);
    final mistakes = ref.watch(dueMistakesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('المراجعة الذكية')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ReviewCard(
            icon: Icons.style_outlined,
            title: 'بطاقات مستحقة',
            value: cards.when(
              data: (v) => v.length.toString(),
              loading: () => '…',
              error: (_, __) => '-',
            ),
          ),
          _ReviewCard(
            icon: Icons.error_outline,
            title: 'أخطاء تحتاج مراجعة',
            value: mistakes.when(
              data: (v) => v.length.toString(),
              loading: () => '…',
              error: (_, __) => '-',
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'المراجعة تتكيف مع إجاباتك وتعيد المحتوى الصعب في أوقات أقرب.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  const _ReviewCard({
    required this.icon,
    required this.title,
    required this.value,
  });
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: CircleAvatar(child: Icon(icon)),
      title: Text(title),
      trailing: Text(value, style: Theme.of(context).textTheme.headlineSmall),
    ),
  );
}
