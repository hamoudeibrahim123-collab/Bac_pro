import '../../core/services/branch_scoped_repositories.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_provider.dart';
import '../../database/database_repositories.dart' as db_repos;
import 'curriculum_document_screen.dart';
import 'curriculum_ingestion_service.dart';
import 'curriculum_repository.dart';

final curriculumRepositoryProvider = Provider<CurriculumRepository>((ref) {
  return CurriculumRepository(ref.watch(databaseProvider));
});

final curriculumDocumentsProvider =
    StreamProvider.autoDispose<List<CurriculumDocument>>((ref) {
      return ref.watch(curriculumRepositoryProvider).watchDocuments();
    });

class CurriculumScreen extends ConsumerWidget {
  const CurriculumScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final documents = ref.watch(curriculumDocumentsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('مصادر المنهاج')),
      body: documents.when(
        data: (items) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _InfoCard(onImport: () => _import(context, ref)),
            const SizedBox(height: 16),
            if (items.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('لم تتم إضافة مصادر بعد.'),
                ),
              ),
            ...items.map(
              (document) => Card(
                child: ListTile(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          CurriculumDocumentScreen(document: document),
                    ),
                  ),
                  leading: const Icon(Icons.picture_as_pdf_rounded),
                  title: Text(document.title),
                  subtitle: Text(
                    '${_sourceLabel(document.sourceType)} • '
                    '${document.pageCount} صفحة • '
                    '${_statusLabel(document.status)}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _confirmDelete(context, ref, document),
                  ),
                ),
              ),
            ),
          ],
        ),
        error: (error, _) => Center(child: Text('تعذر تحميل المصادر\n$error')),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    CurriculumDocument document,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف المصدر؟'),
        content: Text('سيتم حذف «${document.title}» وفهرسه المحلي.'),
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
    if (confirmed == true) {
      try {
        await ref
            .read(curriculumRepositoryProvider)
            .deleteDocument(document.id);
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تعذر حذف المصدر: $error')),
          );
        }
      }
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final sourceType = await showModalBottomSheet<CurriculumSourceType>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'نوع المصدر',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final type in CurriculumSourceType.values)
              ListTile(
                leading: Icon(_sourceIcon(type)),
                title: Text(_sourceLabel(type.value)),
                onTap: () => Navigator.pop(context, type),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (sourceType == null || !context.mounted) return;

    final subjects =
        ref.watch(branchSubjectsProvider).value ?? const <Subject>[];
    final lessons =
        ref.watch(branchLessonsProvider).value ?? const <Lesson>[];

    final selection = await showDialog<_CurriculumLinkSelection>(
      context: context,
      builder: (context) =>
          _CurriculumLinkDialog(subjects: subjects, lessons: lessons),
    );
    if (selection == null || !context.mounted) return;

    try {
      final result =
          await CurriculumIngestionService(ref.read(databaseProvider))
              .pickAndImport(
                sourceType: sourceType,
                subjectId: selection.subjectId,
                lessonId: selection.lessonId,
              );

      if (!context.mounted || result == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.chunks == 0
                ? 'هذا الملف موجود مسبقاً في قاعدة المعرفة.'
                : 'تمت إضافة المصدر: ${result.pages} صفحة، ${result.chunks} مقطع',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('فشل استيراد PDF: $error')));
    }
  }
}

class _CurriculumLinkSelection {
  const _CurriculumLinkSelection({this.subjectId, this.lessonId});
  final int? subjectId;
  final int? lessonId;
}

class _CurriculumLinkDialog extends StatefulWidget {
  const _CurriculumLinkDialog({required this.subjects, required this.lessons});
  final List<Subject> subjects;
  final List<Lesson> lessons;

  @override
  State<_CurriculumLinkDialog> createState() => _CurriculumLinkDialogState();
}

class _CurriculumLinkDialogState extends State<_CurriculumLinkDialog> {
  int? _subjectId;
  int? _lessonId;

  @override
  Widget build(BuildContext context) {
    final filteredLessons = widget.lessons
        .where((lesson) => _subjectId == null || lesson.subjectId == _subjectId)
        .toList();

    return AlertDialog(
      title: const Text('ربط المصدر'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int?>(
              initialValue: _subjectId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'المادة'),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('كل المواد / غير محدد'),
                ),
                ...widget.subjects.map(
                  (subject) => DropdownMenuItem<int?>(
                    value: subject.id,
                    child: Text(subject.name),
                  ),
                ),
              ],
              onChanged: (value) => setState(() {
                _subjectId = value;
                _lessonId = null;
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              initialValue: _lessonId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'الدرس'),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('كل الدروس / غير محدد'),
                ),
                ...filteredLessons.map(
                  (lesson) => DropdownMenuItem<int?>(
                    value: lesson.id,
                    child: Text(lesson.title),
                  ),
                ),
              ],
              onChanged: _subjectId == null
                  ? null
                  : (value) => setState(() => _lessonId = value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _CurriculumLinkSelection(
              subjectId: _subjectId,
              lessonId: _lessonId,
            ),
          ),
          child: const Text('متابعة'),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.onImport});
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'قاعدة معرفة الذكاء الاصطناعي',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'أضف المنهاج والحلول والنماذج كملفات PDF. '
              'سيتم حفظها محلياً واستخراج النص وفهرسته لاستخدامه مع الذكاء الاصطناعي.',
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onImport,
              icon: const Icon(Icons.upload_file_rounded),
              label: const Text('إضافة PDF'),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _sourceIcon(CurriculumSourceType type) {
  switch (type) {
    case CurriculumSourceType.solution:
      return Icons.task_alt_rounded;
    case CurriculumSourceType.model:
      return Icons.school_rounded;
    case CurriculumSourceType.curriculum:
      return Icons.menu_book_rounded;
  }
}

String _sourceLabel(String value) {
  switch (value) {
    case 'solution':
      return 'حلول';
    case 'model':
      return 'نموذج';
    default:
      return 'منهاج';
  }
}

String _statusLabel(String value) {
  switch (value) {
    case 'ready':
      return 'جاهز للبحث';
    case 'indexing':
      return 'قيد الفهرسة';
    case 'error':
      return 'خطأ';
    default:
      return value;
  }
}
