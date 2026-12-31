import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../core/services/branch_scoped_repositories.dart';
import 'flashcards_repository.dart';

class FlashcardsScreen extends ConsumerWidget {
  const FlashcardsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(branchDueFlashcardsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('البطاقات الذكية')),
      body: cards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            Center(child: Text('تعذر تحميل البطاقات: ' + e.toString())),
        data: (items) => items.isEmpty
            ? const Center(child: Text('لا توجد بطاقات مستحقة الآن 🎉'))
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                itemBuilder: (_, i) => _FlashcardTile(card: items[i]),
              ),
      ),
    );
  }
}

class _FlashcardTile extends ConsumerStatefulWidget {
  final Flashcard card;
  const _FlashcardTile({required this.card});
  @override
  ConsumerState<_FlashcardTile> createState() => _FlashcardTileState();
}

class _FlashcardTileState extends ConsumerState<_FlashcardTile> {
  bool shown = false;
  bool busy = false;

  Future<void> _review(int quality) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final saved = await ref.read(flashcardsActionsProvider).review(widget.card, quality);
      if (!saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث هذه البطاقة من جلسة أخرى. حدّث القائمة ثم تابع.')),
        );
        return;
      }
      if (mounted) setState(() => shown = false);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ مراجعة البطاقة: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.card.front,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (shown) Text(widget.card.back),
          TextButton(
            onPressed: () => setState(() => shown = true),
            child: Text(shown ? 'الإجابة ظاهرة' : 'إظهار الإجابة'),
          ),
          if (shown)
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  onPressed: busy ? null : () => _review(1),
                  child: const Text('نسيت'),
                ),
                FilledButton(
                  onPressed: busy ? null : () => _review(4),
                  child: const Text('عرفتها'),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}
