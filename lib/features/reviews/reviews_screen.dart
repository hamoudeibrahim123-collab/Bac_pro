import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../flashcards/flashcards_repository.dart';
import '../mistakes/mistakes_repository.dart';
import '../../core/services/branch_scoped_repositories.dart';

class ReviewsScreen extends ConsumerStatefulWidget {
  const ReviewsScreen({super.key});

  @override
  ConsumerState<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends ConsumerState<ReviewsScreen> {
  int _tab = 0;
  bool _showBack = false;
  int _index = 0;
  bool _busy = false;

  void _next() {
    setState(() {
      _index++;
      _showBack = false;
    });
  }

  Future<void> _reviewFlashcard(Flashcard card, int quality) async {
    setState(() => _busy = true);
    try {
      final saved = await ref.read(flashcardsActionsProvider).review(card, quality);
      if (!saved) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم تحديث هذه البطاقة من جلسة أخرى. اختر البطاقة التالية.')),
          );
        }
        return;
      }
      if (mounted) _next();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ المراجعة: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resolveMistake(Mistake mistake, {required bool understood}) async {
    setState(() => _busy = true);
    try {
      await ref.read(mistakesActionsProvider).resolve(
        mistake,
        understood: understood,
      );
      if (mounted) _next();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ نتيجة الخطأ: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = ref.watch(branchFlashcardsProvider);
    final mistakes = ref.watch(branchDueMistakesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('جلسة المراجعة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: _ModeButton(
                  selected: _tab == 0,
                  label: 'البطاقات',
                  count: cards.value?.length ?? 0,
                  onTap: () => setState(() {
                    _tab = 0;
                    _index = 0;
                    _showBack = false;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ModeButton(
                  selected: _tab == 1,
                  label: 'الأخطاء',
                  count: mistakes.value?.length ?? 0,
                  onTap: () => setState(() {
                    _tab = 1;
                    _index = 0;
                    _showBack = false;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _ReviewStrategyCard(cards: cards, mistakes: mistakes),
          if (_tab == 0)
            cards.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(30),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (e, _) => _ErrorCard(message: e.toString()),
              data: (items) {
                if (items.isEmpty) {
                  return const _DoneCard(
                    title: 'أنهيت مراجعة البطاقات',
                    text: 'لا توجد بطاقات مستحقة الآن. عد لاحقاً للمراجعة المتباعدة.',
                    icon: Icons.task_alt_rounded,
                  );
                }
                final i = _index % items.length;
                final card = items[i];

                return Column(
                  children: [
                    _ProgressCard(
                      current: i + 1,
                      total: items.length,
                      title: 'بطاقة ${i + 1} من ${items.length}',
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              card.front,
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.45,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            if (_showBack) ...[
                              const Divider(height: 30),
                              Text(
                                card.back,
                                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                  height: 1.7,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (!_showBack)
                      FilledButton.icon(
                        onPressed: () => setState(() => _showBack = true),
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('أظهر الإجابة'),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _busy
                                  ? null
                                  : () => _reviewFlashcard(card, 1),
                              child: const Text('نسيتها'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton(
                              onPressed: _busy
                                  ? null
                                  : () => _reviewFlashcard(card, 4),
                              child: const Text('أتقنتها'),
                            ),
                          ),
                        ],
                      ),
                  ],
                );
              },
            )
          else
            mistakes.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(30),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (e, _) => _ErrorCard(message: e.toString()),
              data: (items) {
                if (items.isEmpty) {
                  return const _DoneCard(
                    title: 'لا توجد أخطاء مستحقة',
                    text: 'استمر بحل الأسئلة وسجل الأخطاء التي تتكرر لديك.',
                    icon: Icons.verified_rounded,
                  );
                }

                final i = _index % items.length;
                final mistake = items[i];

                return Column(
                  children: [
                    _ProgressCard(
                      current: i + 1,
                      total: items.length,
                      title: 'خطأ ${i + 1} من ${items.length}',
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.warning_amber_rounded),
                                const SizedBox(width: 8),
                                Text(
                                  mistake.category,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              mistake.note?.isNotEmpty == true
                                  ? mistake.note!
                                  : 'راجع الفكرة المرتبطة بهذا الخطأ.',
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                height: 1.7,
                              ),
                            ),
                            const SizedBox(height: 14),
                            LinearProgressIndicator(value: mistake.mastery / 100),
                            const SizedBox(height: 6),
                            Text('إتقان هذه النقطة: ${mistake.mastery}%'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => _resolveMistake(mistake, understood: false),
                            child: const Text('ما زلت أخطئ'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: _busy
                                ? null
                                : () => _resolveMistake(mistake, understood: true),
                            child: const Text('فهمتها'),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _ReviewStrategyCard extends StatelessWidget {
  const _ReviewStrategyCard({required this.cards, required this.mistakes});
  final AsyncValue<List<Flashcard>> cards;
  final AsyncValue<List<Mistake>> mistakes;
  @override
  Widget build(BuildContext context) {
    final cardCount = cards.value?.length ?? 0;
    final mistakeCount = mistakes.value?.length ?? 0;
    final total = cardCount + mistakeCount;
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('خطة المراجعة', style: TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text(total == 0 ? 'لا يوجد شيء مستحق الآن.' : 'ابدأ بالأخطاء المفتوحة ثم ثبّت المعلومات بالبطاقات.'),
      const SizedBox(height: 8),
      LinearProgressIndicator(value: total == 0 ? 1 : 0),
    ])));
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.selected,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonal(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: selected
            ? Theme.of(context).colorScheme.primaryContainer
            : null,
        foregroundColor: selected
            ? Theme.of(context).colorScheme.primary
            : null,
      ),
      child: Text('${label}  •  ${count}'),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.current,
    required this.total,
    required this.title,
  });

  final int current;
  final int total;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: current / total),
          ],
        ),
      ),
    );
  }
}

class _DoneCard extends StatelessWidget {
  const _DoneCard({
    required this.title,
    required this.text,
    required this.icon,
  });

  final String title;
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 44),
            const SizedBox(height: 10),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Text('تعذر تحميل جلسة المراجعة: ${message}'),
      ),
    );
  }
}
