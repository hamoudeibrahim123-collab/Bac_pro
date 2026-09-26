import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_repositories.dart';
import 'notes_repository.dart';

class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  int? _subjectFilter;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    Note? note,
  }) async {
    final title = TextEditingController(text: note?.title ?? '');
    final content = TextEditingController(text: note?.content ?? '');
    final subjects = ref.read(subjectsProvider).value ?? const <Subject>[];
    final lessons = ref.read(lessonsProvider).value ?? const <Lesson>[];
    var subjectId = note?.subjectId;
    var lessonId = note?.lessonId;

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) {
          final filteredLessons = subjectId == null
              ? const <Lesson>[]
              : lessons.where((l) => l.subjectId == subjectId).toList();

          return AlertDialog(
            title: Text(note == null ? 'ملاحظة جديدة' : 'تعديل الملاحظة'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: title,
                    autofocus: true,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(labelText: 'العنوان'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: content,
                    textDirection: TextDirection.rtl,
                    minLines: 5,
                    maxLines: 10,
                    decoration: const InputDecoration(
                      labelText: 'المحتوى',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: subjectId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'ربط بالمادة'),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('بدون مادة'),
                      ),
                      ...subjects.map(
                        (s) => DropdownMenuItem<int?>(
                          value: s.id,
                          child: Text(s.name),
                        ),
                      ),
                    ],
                    onChanged: (value) => setLocal(() {
                      subjectId = value;
                      lessonId = null;
                    }),
                  ),
                  if (subjectId != null) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int?>(
                      initialValue: lessonId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'ربط بالدرس'),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('بدون درس محدد'),
                        ),
                        ...filteredLessons.map(
                          (lesson) => DropdownMenuItem<int?>(
                            value: lesson.id,
                            child: Text(lesson.title),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setLocal(() => lessonId = value),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () {
                  if (title.text.trim().isEmpty ||
                      content.text.trim().isEmpty) {
                    return;
                  }
                  Navigator.pop(dialogContext, true);
                },
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );

    final titleValue = title.text.trim();
    final contentValue = content.text.trim();
    title.dispose();
    content.dispose();

    if (ok != true || titleValue.isEmpty || contentValue.isEmpty) return;

    try {
      await ref.read(notesRepositoryProvider).save(
            id: note?.id,
            subjectId: subjectId,
            lessonId: lessonId,
            title: titleValue,
            content: contentValue,
          );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ الملاحظة: ' + error.toString())),
        );
      }
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Note note) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الملاحظة؟'),
        content: Text('سيتم حذف «' + note.title + '».'),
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
    if (ok == true) {
      await ref.read(notesRepositoryProvider).delete(note.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(notesProvider);
    final subjects = ref.watch(subjectsProvider).value ?? const <Subject>[];

    return Scaffold(
      appBar: AppBar(title: const Text('ملاحظاتي')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('ملاحظة'),
      ),
      body: notes.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) =>
            Center(child: Text('تعذر تحميل الملاحظات: ' + error.toString())),
        data: (items) {
          final filtered = _subjectFilter == null
              ? items
              : items.where((n) => n.subjectId == _subjectFilter).toList();

          return Column(
            children: [
              if (subjects.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: DropdownButtonFormField<int?>(
                    initialValue: _subjectFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'تصفية حسب المادة',
                      prefixIcon: Icon(Icons.filter_alt_outlined),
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
                    onChanged: (value) =>
                        setState(() => _subjectFilter = value),
                  ),
                ),
              if (filtered.isEmpty)
                Expanded(
                  child: Center(
                    child: Text(
                      items.isEmpty
                          ? 'لا توجد ملاحظات بعد.'
                          : 'لا توجد ملاحظات لهذه المادة.',
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final note = filtered[index];
                      String? subjectName;
                      for (final subject in subjects) {
                        if (subject.id == note.subjectId) {
                          subjectName = subject.name;
                          break;
                        }
                      }

                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.note_alt_outlined),
                          ),
                          title: Text(
                            note.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            (subjectName == null
                                    ? ''
                                    : subjectName + ' • ') +
                                note.content,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => _edit(context, ref, note: note),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(context, ref, note),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
