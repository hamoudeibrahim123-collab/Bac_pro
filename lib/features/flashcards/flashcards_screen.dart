import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_repositories.dart';
import 'flashcards_repository.dart';

class FlashcardsScreen extends ConsumerStatefulWidget {
  const FlashcardsScreen({super.key, this.initialSubjectId});
  final int? initialSubjectId;

  @override
  ConsumerState<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends ConsumerState<FlashcardsScreen> {
  int? _subjectFilter;

  @override
  void initState() {
    super.initState();
    _subjectFilter = widget.initialSubjectId;
  }

  Future<void> _editCard(
    BuildContext context,
    WidgetRef ref, {
    Flashcard? card,
  }) async {
    final front = TextEditingController(text: card?.front ?? '');
    final back = TextEditingController(text: card?.back ?? '');
    final tags = TextEditingController(text: card?.tags ?? '');
    final subjects = ref.read(subjectsProvider).value ?? const <Subject>[];
    final lessons = ref.read(lessonsProvider).value ?? const <Lesson>[];
    var subjectId = card?.subjectId;
    var lessonId = card?.lessonId;
    var difficulty = card?.difficulty ?? 2;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) {
          final filteredLessons = subjectId == null
              ? const <Lesson>[]
              : lessons.where((l) => l.subjectId == subjectId).toList();

          return AlertDialog(
            title: Text(card == null ? 'بطاقة جديدة' : 'تعديل البطاقة'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: front,
                    autofocus: true,
                    minLines: 2,
                    maxLines: 5,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      labelText: 'وجه البطاقة',
                      hintText: 'السؤال أو المصطلح',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: back,
                    minLines: 3,
                    maxLines: 7,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      labelText: 'خلف البطاقة',
                      hintText: 'الإجابة أو الشرح',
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
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: difficulty,
                    decoration: const InputDecoration(labelText: 'الصعوبة'),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('سهل')),
                      DropdownMenuItem(value: 2, child: Text('متوسط')),
                      DropdownMenuItem(value: 3, child: Text('صعب')),
                    ],
                    onChanged: (value) =>
                        setLocal(() => difficulty = value ?? 2),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: tags,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      labelText: 'وسوم',
                      hintText: 'تعريف | قانون | حفظ',
                    ),
                  ),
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
                  if (front.text.trim().isEmpty ||
                      back.text.trim().isEmpty) {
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

    final frontValue = front.text.trim();
    final backValue = back.text.trim();
    final tagsValue = tags.text.trim();
    front.dispose();
    back.dispose();
    tags.dispose();

    if (result != true || frontValue.isEmpty || backValue.isEmpty) return;

    try {
      final actions = ref.read(flashcardsActionsProvider);
      if (card == null) {
        await actions.add(
          subjectId: subjectId,
          lessonId: lessonId,
          front: frontValue,
          back: backValue,
          tags: tagsValue,
          difficulty: difficulty,
        );
      } else {
        await actions.update(
          id: card.id,
          subjectId: subjectId,
          lessonId: lessonId,
          front: frontValue,
          back: backValue,
          tags: tagsValue,
          difficulty: difficulty,
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ البطاقة: ' + error.toString())),
        );
      }
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Flashcard card,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف البطاقة؟'),
        content: Text('سيتم حذف «' + card.front + '» وسجل مراجعاتها.'),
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
      await ref.read(flashcardsActionsProvider).delete(card.id);
    }
  }

  Future<void> _review(
    BuildContext context,
    WidgetRef ref,
    Flashcard card,
    int quality,
  ) async {
    try {
      await ref.read(flashcardsActionsProvider).review(card, quality);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              quality < 3
                  ? 'ستعود هذه البطاقة قريباً للمراجعة.'
                  : 'تم تأجيل البطاقة وفق المراجعة المتباعدة.',
            ),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ المراجعة: ' + error.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = ref.watch(dueFlashcardsProvider);
    final subjects = ref.watch(subjectsProvider).value ?? const <Subject>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('البطاقات الذكية'),
        actions: [
          IconButton(
            tooltip: 'شرح المراجعة المتباعدة',
            onPressed: () => _showInfo(context),
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editCard(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('بطاقة جديدة'),
      ),
      body: cards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            Center(child: Text('تعذر تحميل البطاقات: ' + e.toString())),
        data: (items) {
          final visible = _subjectFilter == null
              ? items
              : items.where((c) => c.subjectId == _subjectFilter).toList();

          return Column(
            children: [
              if (subjects.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: DropdownButtonFormField<int?>(
                    initialValue: _subjectFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'تصفية البطاقات حسب المادة',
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
              if (visible.isEmpty)
                Expanded(
                  child: Center(
                    child: Text(
                      items.isEmpty
                          ? 'لا توجد بطاقات مستحقة الآن.'
                          : 'لا توجد بطاقات مستحقة لهذه المادة.',
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                    itemCount: visible.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final card = visible[index];
                      var shown = false;
                      String? subjectName;
                      for (final subject in subjects) {
                        if (subject.id == card.subjectId) {
                          subjectName = subject.name;
                          break;
                        }
                      }

                      return StatefulBuilder(
                        builder: (context, setLocal) => Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        subjectName ?? 'بطاقة غير مرتبطة',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      onSelected: (value) {
                                        if (value == 'edit') {
                                          _editCard(context, ref, card: card);
                                        } else {
                                          _delete(context, ref, card);
                                        }
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Text('تعديل'),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text('حذف'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  card.front,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                if (shown) ...[
                                  const Divider(height: 24),
                                  Text(
                                    card.back,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyLarge
                                        ?.copyWith(height: 1.65),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () =>
                                              _review(context, ref, card, 1),
                                          child: const Text('نسيت'),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: FilledButton(
                                          onPressed: () =>
                                              _review(context, ref, card, 4),
                                          child: const Text('أتقنتها'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ] else
                                  FilledButton.tonalIcon(
                                    onPressed: () =>
                                        setLocal(() => shown = true),
                                    icon: const Icon(Icons.visibility_outlined),
                                    label: const Text('أظهر الإجابة'),
                                  ),
                              ],
                            ),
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

  void _showInfo(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => const SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'المراجعة المتباعدة',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 10),
              Text(
                'أظهر الإجابة، قيّم تذكّرك بصدق، وسيحدد التطبيق موعد المراجعة التالية. '
                'البطاقات التي تنساها تعود أسرع، والمتقنة تتباعد أكثر.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
