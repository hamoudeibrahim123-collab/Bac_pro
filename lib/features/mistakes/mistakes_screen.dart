import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/services/branch_scoped_repositories.dart';

import 'mistakes_repository.dart';

class MistakesScreen extends ConsumerWidget {
  const MistakesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(branchMistakesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('دفتر الأخطاء')),
      body: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            Center(child: Text('تعذر تحميل الأخطاء: ' + e.toString())),
        data: (list) => list.isEmpty
            ? const Center(child: Text('ممتاز — لا توجد أخطاء مسجلة.'))
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final m = list[i];
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.warning_amber_outlined),
                      title: Text(m.category),
                      subtitle: Text('الإتقان: ' + m.mastery.toString() + '%'),
                      trailing: Wrap(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.school_outlined),
                            tooltip: 'شرح الخطأ',
                            onPressed: () => context.push(
                              AppRoutes.smartTutor +
                                  '?q=' +
                                  Uri.encodeComponent(
                                    'لدي هذا الخطأ في الدراسة: ' +
                                        m.category +
                                        '. اشرح سبب الخطأ وكيف أتجنبه، ثم أعطني سؤالاً قصيراً للتأكد من الفهم.',
                                  ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () async {
                              try {
                                await ref
                                    .read(mistakesActionsProvider)
                                    .resolve(m, understood: false);
                              } catch (error) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('تعذر حفظ النتيجة: $error'),
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.check_circle_outline),
                            onPressed: () async {
                              try {
                                await ref
                                    .read(mistakesActionsProvider)
                                    .resolve(m, understood: true);
                              } catch (error) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('تعذر حفظ النتيجة: $error'),
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
