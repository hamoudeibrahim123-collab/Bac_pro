import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import 'exam_paper_repository.dart';

class ExamPapersScreen extends ConsumerWidget {
  const ExamPapersScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final papers = ref.watch(examPapersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('الدورات والنماذج')),
      body: papers.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذر تحميل الامتحانات\\n$e')),
        data: (items) => items.isEmpty
            ? const Center(
                child: Text('ستظهر هنا أسئلة الدورات والنماذج بعد إضافتها.'),
              )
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
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => _showPaper(context, paper),
                    ),
                  );
                },
              ),
      ),
    );
  }

  void _showPaper(BuildContext context, ExamPaper paper) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(paper.title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text('${paper.year} • ${paper.branch} • ${paper.session}'),
              const SizedBox(height: 16),
              const Text(
                'الأسئلة والحل وسلم التصحيح سيظهرون هنا عند ربط ملفاتهم.',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
