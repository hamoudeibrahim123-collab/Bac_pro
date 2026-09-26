import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_repositories.dart';
import 'formulas_repository.dart';

class FormulasScreen extends ConsumerStatefulWidget {
  const FormulasScreen({super.key});

  @override
  ConsumerState<FormulasScreen> createState() => _FormulasScreenState();
}

class _FormulasScreenState extends ConsumerState<FormulasScreen> {
  int? _subjectFilter;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    Formula? formula,
  }) async {
    final name = TextEditingController(text: formula?.name ?? '');
    final expression = TextEditingController(text: formula?.expression ?? '');
    final description =
        TextEditingController(text: formula?.description ?? '');
    final subjects =
        ref.read(subjectsProvider).value ?? const <Subject>[];
    final lessons =
        ref.read(lessonsProvider).value ?? const <Lesson>[];
    var subjectId = formula?.subjectId;
    var lessonId = formula?.lessonId;

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) {
          final filteredLessons = subjectId == null
              ? const <Lesson>[]
              : lessons.where((l) => l.subjectId == subjectId).toList();

          return AlertDialog(
            title: Text(formula == null ? 'قانون جديد' : 'تعديل القانون'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    autofocus: true,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      labelText: 'اسم القانون',
                      hintText: 'مثال: قانون نيوتن الثاني',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: expression,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'الصيغة',
                      hintText: 'F = m × a',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: description,
                    minLines: 2,
                    maxLines: 5,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      labelText: 'شرح مختصر',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: subjectId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'المادة'),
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
                      decoration: const InputDecoration(labelText: 'الدرس'),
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
                  if (name.text.trim().isEmpty ||
                      expression.text.trim().isEmpty) {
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

    final nameValue = name.text.trim();
    final expressionValue = expression.text.trim();
    final descriptionValue = description.text.trim();
    name.dispose();
    expression.dispose();
    description.dispose();

    if (ok != true || nameValue.isEmpty || expressionValue.isEmpty) return;

    try {
      await ref.read(formulasRepositoryProvider).save(
            id: formula?.id,
            subjectId: subjectId,
            lessonId: lessonId,
            name: nameValue,
            expression: expressionValue,
            description:
                descriptionValue.isEmpty ? null : descriptionValue,
          );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ القانون: ' + error.toString())),
        );
      }
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Formula formula,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف القانون؟'),
        content: Text('سيتم حذف «' + formula.name + '».'),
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
      await ref.read(formulasRepositoryProvider).delete(formula.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final formulas = ref.watch(formulasProvider);
    final subjects =
        ref.watch(subjectsProvider).value ?? const <Subject>[];

    return Scaffold(
      appBar: AppBar(title: const Text('القوانين والصيغ')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('قانون جديد'),
      ),
      body: formulas.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) =>
            Center(child: Text('تعذر تحميل القوانين: ' + error.toString())),
        data: (items) {
          final filtered = _subjectFilter == null
              ? items
              : items.where((f) => f.subjectId == _subjectFilter).toList();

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
                          ? 'لا توجد قوانين بعد.'
                          : 'لا توجد قوانين لهذه المادة.',
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final formula = filtered[index];
                      String? subjectName;
                      for (final subject in subjects) {
                        if (subject.id == formula.subjectId) {
                          subjectName = subject.name;
                          break;
                        }
                      }

                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.functions_outlined),
                          ),
                          title: Text(
                            formula.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            (subjectName == null
                                    ? ''
                                    : subjectName + ' • ') +
                                formula.expression +
                                (formula.description == null
                                    ? ''
                                    : '\n' + formula.description!),
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () =>
                              _edit(context, ref, formula: formula),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () =>
                                _delete(context, ref, formula),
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
