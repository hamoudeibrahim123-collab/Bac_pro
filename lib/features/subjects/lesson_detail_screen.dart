import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/widgets/error_state.dart';
import '../../core/ui/widgets/loading_state.dart';
import '../../core/widgets/bac_pro_brand_mark.dart';
import '../../database/app_database.dart';
import '../../database/database_repositories.dart';

class LessonDetailScreen extends ConsumerWidget {
  const LessonDetailScreen({
    super.key,
    required this.subjectId,
    required this.lessonId,
  });
  final int subjectId;
  final int lessonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lesson = ref.watch(lessonByIdProvider(lessonId));
    return lesson.when(
      loading: () =>
          const Scaffold(body: LoadingState(message: 'جاري تحميل الدرس...')),
      error: (e, s) => Scaffold(
        body: ErrorState(
          message: 'تعذر تحميل الدرس: ' + e.toString(),
          onRetry: () => ref.invalidate(lessonByIdProvider(lessonId)),
        ),
      ),
      data: (value) {
        if (value == null || value.subjectId != subjectId) {
          return const Scaffold(
            body: Center(child: Text('الدرس غير موجود في هذه المادة.')),
          );
        }
        return _LessonWorkspace(lesson: value);
      },
    );
  }
}

class _LessonWorkspace extends ConsumerWidget {
  const _LessonWorkspace({required this.lesson});
  final Lesson lesson;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = <Widget>[
      _Content(
        lesson: lesson,
        sessions: ref.watch(lessonStudySessionsProvider(lesson.id)),
      ),
      _Tasks(
        tasks: ref.watch(lessonTasksProvider(lesson.id)),
        lessonId: lesson.id,
      ),
      _Cards(
        cards: ref.watch(lessonFlashcardsProvider(lesson.id)),
        lessonId: lesson.id,
      ),
      _Questions(
        questions: ref.watch(lessonQuestionsProvider(lesson.id)),
        lessonId: lesson.id,
      ),
      _ExamAndMistakes(
        examQuestions: ref.watch(lessonExamQuestionsProvider(lesson.id)),
        mistakes: ref.watch(lessonMistakesProvider(lesson.id)),
      ),
      _NotesAndFormulas(
        notes: ref.watch(lessonNotesProvider(lesson.id)),
        formulas: ref.watch(lessonFormulasProvider(lesson.id)),
        lessonId: lesson.id,
      ),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          leading: const Padding(
            padding: EdgeInsets.all(8),
            child: BacProBrandMark(size: 40),
          ),
          title: Text(lesson.title),
          actions: [
            IconButton(
              onPressed: () => _edit(context, ref),
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'تعديل',
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'المحتوى'),
              Tab(text: 'المهام'),
              Tab(text: 'البطاقات'),
              Tab(text: 'الأسئلة'),
              Tab(text: 'الامتحان والأخطاء'),
              Tab(text: 'الملاحظات والقوانين'),
            ],
          ),
        ),
        body: TabBarView(children: tabs),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final title = TextEditingController(text: lesson.title);
    final description = TextEditingController(text: lesson.description ?? '');
    final minutes = TextEditingController(
      text: lesson.estimatedMinutes.toString(),
    );
    final mastery = TextEditingController(text: lesson.mastery.toString());
    final result = await showDialog<List<String>>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تعديل الدرس'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'عنوان الدرس'),
              ),
              TextField(
                controller: description,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'المحتوى / الوصف'),
              ),
              TextField(
                controller: minutes,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'الدقائق المتوقعة',
                ),
              ),
              TextField(
                controller: mastery,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'الإتقان %'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, [
              title.text.trim(),
              description.text.trim(),
              minutes.text,
              mastery.text,
            ]),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    title.dispose();
    description.dispose();
    minutes.dispose();
    mastery.dispose();
    if (result == null || !context.mounted) return;
    final m = int.tryParse(result[2]);
    final p = int.tryParse(result[3]);
    if (result[0].isEmpty || m == null || p == null) return;
    try {
      await ref
          .read(databaseActionsProvider)
          .updateLesson(
            id: lesson.id,
            title: result[0],
            description: result[1],
            estimatedMinutes: m,
            mastery: p,
          );
    } catch (e) {
      if (context.mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('تعذر الحفظ: ' + e.toString())));
    }
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.lesson, required this.sessions});
  final Lesson lesson;
  final AsyncValue<List<StudySession>> sessions;
  @override
  Widget build(BuildContext context) {
    final items = sessions.value ?? const <StudySession>[];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lesson.title,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                Text(
                  lesson.description?.trim().isNotEmpty == true
                      ? lesson.description!
                      : 'أضف محتوى الدرس من زر التعديل.',
                ),
                const SizedBox(height: 16),
                LinearProgressIndicator(
                  value: lesson.mastery.clamp(0, 100) / 100,
                ),
                const SizedBox(height: 8),
                Text(
                  'الإتقان ' +
                      lesson.mastery.toString() +
                      '% • ' +
                      lesson.estimatedMinutes.toString() +
                      ' دقيقة متوقعة',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.timer_outlined),
            title: const Text('جلسات الدراسة'),
            subtitle: Text(items.length.toString() + ' جلسة مرتبطة بهذا الدرس'),
          ),
        ),
        ...items
            .take(10)
            .map(
              (s) => ListTile(
                leading: const Icon(Icons.history),
                title: Text(
                  s.durationMinutes.toString() + ' دقيقة • ' + s.sessionType,
                ),
                subtitle: Text(s.startedAt.toLocal().toString()),
              ),
            ),
      ],
    );
  }
}

class _Tasks extends ConsumerWidget {
  const _Tasks({required this.tasks, required this.lessonId});
  final AsyncValue<List<Task>> tasks;
  final int lessonId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = tasks.value ?? const <Task>[];
    if (tasks.isLoading)
      return const LoadingState(message: 'جاري تحميل المهام...');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (items.isEmpty) const Text('لا توجد مهام مرتبطة بهذا الدرس.'),
        ...items.map(
          (t) => Card(
            child: CheckboxListTile(
              value: t.completed,
              onChanged: t.completed
                  ? null
                  : (_) => ref.read(databaseActionsProvider).completeTask(t.id),
              title: Text(t.title),
              subtitle: Text(
                t.estimatedMinutes.toString() +
                    ' دقيقة • أولوية ' +
                    t.priority.toString(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Cards extends ConsumerWidget {
  const _Cards({required this.cards, required this.lessonId});
  final AsyncValue<List<Flashcard>> cards;
  final int lessonId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = cards.value ?? const <Flashcard>[];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (cards.isLoading)
          const LoadingState(message: 'جاري تحميل البطاقات...'),
        if (items.isEmpty && !cards.isLoading)
          const Text('لا توجد بطاقات لهذا الدرس بعد.'),
        ...items.map(
          (c) => Card(
            child: ListTile(
              leading: const Icon(Icons.style_outlined),
              title: Text(c.front),
              subtitle: Text(c.back),
            ),
          ),
        ),
      ],
    );
  }
}

class _Questions extends StatelessWidget {
  const _Questions({required this.questions, required this.lessonId});
  final AsyncValue<List<Question>> questions;
  final int lessonId;
  @override
  Widget build(BuildContext context) {
    final items = questions.value ?? const <Question>[];
    if (questions.isLoading)
      return const LoadingState(message: 'جاري تحميل الأسئلة...');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (items.isEmpty) const Text('لا توجد أسئلة لهذا الدرس بعد.'),
        ...items.map(
          (q) => Card(
            child: ExpansionTile(
              title: Text(q.question),
              subtitle: Text('الصعوبة ' + q.difficulty.toString() + '/3'),
              children: [
                ListTile(
                  title: const Text('الإجابة'),
                  subtitle: Text(q.answer),
                ),
                if (q.explanation?.isNotEmpty == true)
                  ListTile(
                    title: const Text('الشرح'),
                    subtitle: Text(q.explanation!),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ExamAndMistakes extends StatelessWidget {
  const _ExamAndMistakes({
    required this.examQuestions,
    required this.mistakes,
  });

  final AsyncValue<List<ExamQuestion>> examQuestions;
  final AsyncValue<List<Mistake>> mistakes;

  @override
  Widget build(BuildContext context) {
    final questions = examQuestions.value ?? const <ExamQuestion>[];
    final errors = mistakes.value ?? const <Mistake>[];
    final openErrors = errors.where((mistake) => mistake.mastery < 80).length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.assignment_outlined),
            title: const Text('أسئلة الامتحانات المرتبطة بهذا الدرس'),
            subtitle: Text(questions.length.toString() + ' سؤال امتحاني'),
          ),
        ),
        if (examQuestions.isLoading)
          const LoadingState(message: 'جاري تحميل الأسئلة الامتحانية...'),
        if (questions.isEmpty && !examQuestions.isLoading)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'لا توجد أسئلة امتحانية مرتبطة بهذا الدرس حتى الآن. '
              'عند ربط سؤال امتحاني بالدرس سيظهر هنا تلقائياً.',
            ),
          ),
        ...questions.map(
          (question) => Card(
            child: ListTile(
              leading: CircleAvatar(
                child: Text(question.questionNumber.toString()),
              ),
              title: Text(question.content),
              subtitle: Text(
                'الصعوبة ' +
                    question.difficulty.toString() +
                    '/3' +
                    (question.mark == null
                        ? ''
                        : ' • العلامة ' + question.mark.toString()),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            leading: const Icon(Icons.error_outline_rounded),
            title: const Text('أخطاء هذا الدرس'),
            subtitle: Text(
              openErrors.toString() +
                  ' أخطاء مفتوحة من ' +
                  errors.length.toString() +
                  ' إجمالي الأخطاء',
            ),
          ),
        ),
        if (mistakes.isLoading)
          const LoadingState(message: 'جاري تحميل أخطاء الدرس...'),
        if (errors.isEmpty && !mistakes.isLoading)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'لم تسجل أخطاء لهذا الدرس بعد. '
              'الأخطاء الناتجة عن الامتحانات ستصل إلى هنا تلقائياً.',
            ),
          ),
        ...errors.map(
          (mistake) => Card(
            child: ListTile(
              leading: Icon(
                mistake.mastery < 80
                    ? Icons.warning_amber_rounded
                    : Icons.check_circle_outline,
              ),
              title: Text(
                mistake.note?.isNotEmpty == true
                    ? mistake.note!
                    : 'خطأ يحتاج إعادة تدريب',
              ),
              subtitle: Text(
                'التصنيف: ' +
                    mistake.category +
                    ' • الإتقان ' +
                    mistake.mastery.toString() +
                    '%',
              ),
              trailing: Text(mistake.repetitions.toString() + '×'),
            ),
          ),
        ),
      ],
    );
  }
}

class _NotesAndFormulas extends StatelessWidget {
  const _NotesAndFormulas({
    required this.notes,
    required this.formulas,
    required this.lessonId,
  });
  final AsyncValue<List<Note>> notes;
  final AsyncValue<List<Formula>> formulas;
  final int lessonId;
  @override
  Widget build(BuildContext context) {
    final ns = notes.value ?? const <Note>[];
    final fs = formulas.value ?? const <Formula>[];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'ملاحظات الدرس',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w900),
        ),
        if (ns.isEmpty) const Text('لا توجد ملاحظات لهذا الدرس.'),
        ...ns.map(
          (n) => Card(
            child: ListTile(title: Text(n.title), subtitle: Text(n.content)),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'القوانين والمعادلات',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w900),
        ),
        if (fs.isEmpty) const Text('لا توجد قوانين مرتبطة بهذا الدرس.'),
        ...fs.map(
          (f) => Card(
            child: ListTile(
              title: Text(f.name),
              subtitle: Text(
                f.expression +
                    (f.description?.isNotEmpty == true
                        ? '\n' + f.description!
                        : ''),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
