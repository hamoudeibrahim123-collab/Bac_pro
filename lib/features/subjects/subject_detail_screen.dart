import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/bac_pro_brand_mark.dart';
import '../../database/app_database.dart';
import '../../database/database_provider.dart';
import '../../database/database_repositories.dart';

class SubjectDetailScreen extends ConsumerWidget {
  const SubjectDetailScreen({super.key, required this.subjectId});
  final int subjectId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return StreamBuilder<Subject?>(
      stream: (db.select(
        db.subjects,
      )..where((t) => t.id.equals(subjectId))).watchSingleOrNull(),
      builder: (context, s) {
        final subject = s.data;
        if (s.connectionState == ConnectionState.waiting)
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        if (subject == null)
          return const Scaffold(
            body: Center(child: Text('المادة غير موجودة.')),
          );
        return _Workspace(subject: subject);
      },
    );
  }
}

class _Workspace extends ConsumerWidget {
  const _Workspace({required this.subject});
  final Subject subject;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final lessons = (db.select(
      db.lessons,
    )..where((t) => t.subjectId.equals(subject.id))).watch();
    final tasks = (db.select(
      db.tasks,
    )..where((t) => t.subjectId.equals(subject.id))).watch();
    final cards = (db.select(
      db.flashcards,
    )..where((t) => t.subjectId.equals(subject.id))).watch();
    final questions = (db.select(
      db.questions,
    )..where((t) => t.subjectId.equals(subject.id))).watch();
    final mistakes = (db.select(
      db.mistakes,
    )..where((t) => t.subjectId.equals(subject.id))).watch();
    final sessions = (db.select(
      db.studySessions,
    )..where((t) => t.subjectId.equals(subject.id))).watch();
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          leading: const Padding(
            padding: EdgeInsets.all(8),
            child: BacProBrandMark(size: 40),
          ),
          title: Text(subject.name),
          actions: [
            IconButton(
              onPressed: () => context.push('/subject-assessment'),
              icon: const Icon(Icons.speed_rounded),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'نظرة عامة'),
              Tab(text: 'الدروس'),
              Tab(text: 'المهام'),
              Tab(text: 'المراجعة'),
              Tab(text: 'الأسئلة'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _addMenu(context, ref),
          icon: const Icon(Icons.add),
          label: const Text('إضافة'),
        ),
        body: TabBarView(
          children: [
            _Overview(
              subject: subject,
              lessons: lessons,
              tasks: tasks,
              cards: cards,
              mistakes: mistakes,
              sessions: sessions,
            ),
            StreamBuilder<List<Lesson>>(
              stream: lessons,
              builder: (context, snapshot) {
                final items = snapshot.data ?? const <Lesson>[];
                if (items.isEmpty)
                  return const Center(child: Text('لا توجد دروس بعد.'));
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final lesson = items[index];
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.menu_book_outlined),
                        title: Text(lesson.title),
                        subtitle: Text(
                          lesson.estimatedMinutes.toString() +
                              ' دقيقة • إتقان ' +
                              lesson.mastery.toString() +
                              '%',
                        ),
                        onTap: () => context.push(
                          '/subjects/' +
                              subject.id.toString() +
                              '/lessons/' +
                              lesson.id.toString(),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            _Tasks(stream: tasks),
            _Review(cards: cards, mistakes: mistakes),
            _Items<Question>(
              stream: questions,
              empty: 'لا توجد أسئلة بعد.',
              title: (x) => x.question,
              subtitle: (x) =>
                  'الصعوبة ' +
                  x.difficulty.toString() +
                  '/3 • الإجابة: ' +
                  x.answer,
              icon: Icons.quiz_outlined,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addMenu(BuildContext context, WidgetRef ref) async {
    final type = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Wrap(
          children: [
            _choice(c, 'lesson', Icons.menu_book_outlined, 'إضافة درس'),
            _choice(c, 'task', Icons.task_alt, 'إضافة مهمة'),
            _choice(c, 'card', Icons.style_outlined, 'إضافة بطاقة مراجعة'),
            _choice(c, 'question', Icons.quiz_outlined, 'إضافة سؤال'),
          ],
        ),
      ),
    );
    if (!context.mounted || type == null) return;
    final a = ref.read(databaseActionsProvider);
    try {
      if (type == 'lesson') {
        final title = await _ask(context, 'إضافة درس', 'عنوان الدرس');
        if (title != null && title.isNotEmpty)
          await a.addLesson(subjectId: subject.id, title: title);
      } else if (type == 'task') {
        final title = await _ask(context, 'إضافة مهمة', 'اسم المهمة');
        if (title != null && title.isNotEmpty)
          await a.addTask(title: title, subjectId: subject.id);
      } else if (type == 'card') {
        final front = await _ask(context, 'بطاقة', 'السؤال أو المصطلح');
        if (front == null || front.isEmpty) return;
        final back = await _ask(context, 'بطاقة', 'الإجابة');
        if (back != null && back.isNotEmpty)
          await a.addFlashcard(front: front, back: back, subjectId: subject.id);
      } else {
        final question = await _ask(context, 'سؤال', 'نص السؤال');
        if (question == null || question.isEmpty) return;
        final answer = await _ask(context, 'إجابة', 'الإجابة الصحيحة');
        if (answer != null && answer.isNotEmpty)
          await a.addQuestion(
            question: question,
            answer: answer,
            subjectId: subject.id,
          );
      }
    } catch (e) {
      if (context.mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('تعذر الحفظ: ' + e.toString())));
    }
  }

  Widget _choice(BuildContext c, String value, IconData icon, String title) =>
      ListTile(
        leading: Icon(icon),
        title: Text(title),
        onTap: () => Navigator.pop(c, value),
      );
  Future<String?> _ask(BuildContext context, String title, String label) async {
    final c = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, c.text.trim()),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    c.dispose();
    return value;
  }
}

class _Overview extends StatelessWidget {
  const _Overview({
    required this.subject,
    required this.lessons,
    required this.tasks,
    required this.cards,
    required this.mistakes,
    required this.sessions,
  });
  final Subject subject;
  final Stream<List<Lesson>> lessons;
  final Stream<List<Task>> tasks;
  final Stream<List<Flashcard>> cards;
  final Stream<List<Mistake>> mistakes;
  final Stream<List<StudySession>> sessions;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
    children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Theme.of(context).colorScheme.primary,
              Theme.of(context).colorScheme.secondary,
            ],
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            const BacProBrandMark(size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'مساحة ' + subject.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'الهدف ' +
                        subject.targetMastery.toString() +
                        '% • المعامل ' +
                        subject.coefficient.toString(),
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      _count(lessons, 'الدروس', Icons.menu_book_outlined, (x) => x.length),
      _count(
        tasks,
        'المهام المفتوحة',
        Icons.task_alt,
        (x) => x.where((e) => !e.completed).length,
      ),
      _count(cards, 'بطاقات المراجعة', Icons.style_outlined, (x) => x.length),
      _count(
        mistakes,
        'نقاط الضعف',
        Icons.warning_amber_rounded,
        (x) => x.where((e) => e.mastery < 80).length,
      ),
      StreamBuilder<List<StudySession>>(
        stream: sessions,
        builder: (_, s) {
          final m = (s.data ?? const <StudySession>[])
              .where((e) => e.isFocusSession)
              .fold<int>(0, (a, e) => a + e.durationMinutes);
          return _metric(
            'وقت الدراسة',
            m.toString() + ' دقيقة',
            Icons.timer_outlined,
          );
        },
      ),
      const Card(
        child: ListTile(
          leading: Icon(Icons.auto_graph_rounded),
          title: Text('مسار المادة'),
          subtitle: Text(
            'ابنِ الدروس والمهام والبطاقات والأسئلة من مكان واحد.',
          ),
        ),
      ),
    ],
  );
  Widget _count<T>(
    Stream<List<T>> stream,
    String title,
    IconData icon,
    int Function(List<T>) count,
  ) => StreamBuilder<List<T>>(
    stream: stream,
    builder: (_, s) =>
        _metric(title, count(s.data ?? const []).toString(), icon),
  );
  Widget _metric(String title, String value, IconData icon) => Card(
    child: ListTile(
      leading: CircleAvatar(child: Icon(icon)),
      title: Text(title),
      trailing: Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
  );
}

class _Items<T> extends StatelessWidget {
  const _Items({
    required this.stream,
    required this.empty,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
  final Stream<List<T>> stream;
  final String empty;
  final String Function(T) title;
  final String Function(T) subtitle;
  final IconData icon;
  @override
  Widget build(BuildContext context) => StreamBuilder<List<T>>(
    stream: stream,
    builder: (_, s) {
      final items = s.data ?? const [];
      if (items.isEmpty) return Center(child: Text(empty));
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        itemCount: items.length,
        itemBuilder: (_, i) => Card(
          child: ListTile(
            leading: Icon(icon),
            title: Text(title(items[i])),
            subtitle: Text(subtitle(items[i])),
          ),
        ),
      );
    },
  );
}

class _Tasks extends ConsumerWidget {
  const _Tasks({required this.stream});
  final Stream<List<Task>> stream;
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      StreamBuilder<List<Task>>(
        stream: stream,
        builder: (_, s) {
          final items = s.data ?? const <Task>[];
          if (items.isEmpty)
            return const Center(child: Text('لا توجد مهام لهذه المادة.'));
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final x = items[i];
              return Card(
                child: CheckboxListTile(
                  value: x.completed,
                  onChanged: x.completed
                      ? null
                      : (_) => ref
                            .read(databaseActionsProvider)
                            .completeTask(x.id),
                  title: Text(x.title),
                  subtitle: Text(
                    x.estimatedMinutes.toString() +
                        ' دقيقة • أولوية ' +
                        x.priority.toString(),
                  ),
                ),
              );
            },
          );
        },
      );
}

class _Review extends StatelessWidget {
  const _Review({required this.cards, required this.mistakes});
  final Stream<List<Flashcard>> cards;
  final Stream<List<Mistake>> mistakes;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
    children: [
      const Text(
        'بطاقات المراجعة',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
      ),
      StreamBuilder<List<Flashcard>>(
        stream: cards,
        builder: (_, s) => Column(
          children: (s.data ?? const <Flashcard>[])
              .take(10)
              .map(
                (x) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.style_outlined),
                    title: Text(x.front),
                    subtitle: Text(x.tags.isEmpty ? 'مراجعة ذكية' : x.tags),
                  ),
                ),
              )
              .toList(),
        ),
      ),
      const SizedBox(height: 16),
      const Text(
        'نقاط الضعف',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
      ),
      StreamBuilder<List<Mistake>>(
        stream: mistakes,
        builder: (_, s) => Column(
          children: (s.data ?? const <Mistake>[])
              .take(10)
              .map(
                (x) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.warning_amber_rounded),
                    title: Text(
                      x.note?.isNotEmpty == true ? x.note! : 'خطأ يحتاج مراجعة',
                    ),
                    subtitle: Text('الإتقان ' + x.mastery.toString() + '%'),
                  ),
                ),
              )
              .toList(),
        ),
      ),
    ],
  );
}
