import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/bac_pro_brand_mark.dart';
import '../../database/app_database.dart';
import '../../database/database_provider.dart';
import '../../database/database_repositories.dart';
import '../mistakes/mistakes_repository.dart';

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
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final subject = snapshot.data;
        if (subject == null) {
          return const Scaffold(
            body: Center(child: Text('المادة غير موجودة.')),
          );
        }
        return _SubjectWorkspace(subject: subject);
      },
    );
  }
}

class _SubjectWorkspace extends ConsumerWidget {
  const _SubjectWorkspace({required this.subject});

  final Subject subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 7,
      child: Scaffold(
        appBar: AppBar(
          leading: const Padding(
            padding: EdgeInsets.all(8),
            child: BacProBrandMark(size: 40),
          ),
          title: Text(subject.name),
          actions: [
            IconButton(
              tooltip: 'تقييم المادة',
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
              Tab(text: 'الامتحانات'),
              Tab(text: 'الملاحظات والقوانين'),
              Tab(text: 'الأخطاء'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showAddMenu(context, ref),
          icon: const Icon(Icons.add_rounded),
          label: const Text('إضافة'),
        ),
        body: TabBarView(
          children: [
            _Overview(subject: subject),
            _Lessons(subjectId: subject.id),
            _Tasks(subjectId: subject.id),
            _Review(subjectId: subject.id),
            _Exams(subjectId: subject.id),
            _NotesAndFormulas(subjectId: subject.id),
            _Mistakes(subjectId: subject.id),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddMenu(BuildContext context, WidgetRef ref) async {
    final type = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            _choice(context, 'lesson', Icons.menu_book_outlined, 'إضافة درس'),
            _choice(context, 'task', Icons.task_alt_rounded, 'إضافة مهمة'),
            _choice(
              context,
              'card',
              Icons.style_outlined,
              'إضافة بطاقة مراجعة',
            ),
            _choice(context, 'question', Icons.quiz_outlined, 'إضافة سؤال'),
            _choice(
              context,
              'note',
              Icons.sticky_note_2_outlined,
              'إضافة ملاحظة',
            ),
            _choice(context, 'formula', Icons.functions_rounded, 'إضافة قانون'),
          ],
        ),
      ),
    );
    if (!context.mounted || type == null) return;

    final actions = ref.read(databaseActionsProvider);
    try {
      if (type == 'lesson') {
        final value = await _textDialog(context, 'إضافة درس', 'عنوان الدرس');
        if (value != null) {
          await actions.addLesson(subjectId: subject.id, title: value);
        }
      } else if (type == 'task') {
        final value = await _textDialog(context, 'إضافة مهمة', 'اسم المهمة');
        if (value != null) {
          await actions.addTask(title: value, subjectId: subject.id);
        }
      } else if (type == 'card') {
        final front = await _textDialog(
          context,
          'بطاقة مراجعة',
          'السؤال أو المصطلح',
        );
        if (front == null) return;
        final back = await _textDialog(context, 'بطاقة مراجعة', 'الإجابة');
        if (back != null) {
          await actions.addFlashcard(
            front: front,
            back: back,
            subjectId: subject.id,
          );
        }
      } else if (type == 'question') {
        final question = await _textDialog(context, 'إضافة سؤال', 'نص السؤال');
        if (question == null) return;
        final answer = await _textDialog(
          context,
          'إضافة سؤال',
          'الإجابة الصحيحة',
        );
        if (answer != null) {
          await actions.addQuestion(
            question: question,
            answer: answer,
            subjectId: subject.id,
          );
        }
      } else if (type == 'note') {
        final title = await _textDialog(
          context,
          'إضافة ملاحظة',
          'عنوان الملاحظة',
        );
        if (title == null) return;
        final body = await _textDialog(
          context,
          'إضافة ملاحظة',
          'محتوى الملاحظة',
        );
        if (body != null) {
          await actions.addNote(
            title: title,
            content: body,
            subjectId: subject.id,
          );
        }
      } else if (type == 'formula') {
        final name = await _textDialog(context, 'إضافة قانون', 'اسم القانون');
        if (name == null) return;
        final expression = await _textDialog(context, 'إضافة قانون', 'الصيغة');
        if (expression != null) {
          await actions.addFormula(
            name: name,
            expression: expression,
            subjectId: subject.id,
          );
        }
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر الحفظ: ' + error.toString())),
        );
      }
    }
  }

  Widget _choice(
    BuildContext context,
    String value,
    IconData icon,
    String title,
  ) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      onTap: () => Navigator.pop(context, value),
    );
  }

  Future<String?> _textDialog(
    BuildContext context,
    String title,
    String label,
  ) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: label.contains('محتوى') || label.contains('صيغة') ? 5 : 2,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }
}

class _Overview extends ConsumerWidget {
  const _Overview({required this.subject});

  final Subject subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lessons =
        ref.watch(subjectLessonsProvider(subject.id)).value ?? const <Lesson>[];
    final tasks =
        ref.watch(subjectTasksProvider(subject.id)).value ?? const <Task>[];
    final cards =
        ref.watch(subjectFlashcardsProvider(subject.id)).value ??
        const <Flashcard>[];
    final mistakes =
        ref.watch(subjectMistakesProvider(subject.id)).value ??
        const <Mistake>[];
    final notes =
        ref.watch(subjectNotesProvider(subject.id)).value ?? const <Note>[];
    final formulas =
        ref.watch(subjectFormulasProvider(subject.id)).value ??
        const <Formula>[];
    final papers =
        ref.watch(subjectExamPapersProvider(subject.id)).value ??
        const <ExamPaper>[];
    final attempts =
        ref.watch(subjectExamAttemptsProvider(subject.id)).value ??
        const <ExamAttempt>[];
    final completedAttempts = attempts.where(
      (attempt) => attempt.finishedAt != null,
    );
    final answered = completedAttempts.fold<int>(
      0,
      (sum, attempt) =>
          sum + attempt.answeredQuestions.clamp(0, attempt.totalQuestions),
    );
    final correct = completedAttempts.fold<int>(
      0,
      (sum, attempt) =>
          sum + attempt.correctQuestions.clamp(0, attempt.answeredQuestions),
    );
    final examAccuracy = answered == 0
        ? null
        : (correct / answered * 100).round();
    final documents =
        ref.watch(subjectCurriculumDocumentsProvider(subject.id)).value ??
        const <CurriculumDocument>[];
    final mastery = ref.watch(subjectMasteryProvider(subject.id)).value ?? 0;
    final totalMinutes =
        ref.watch(subjectStudyMinutesProvider(subject.id)).value ?? 0;
    final academicMinutes =
        ref.watch(subjectAcademicYearMinutesProvider(subject.id)).value ?? 0;
    final dueCards = cards.where((card) {
      final next = card.nextReviewAt;
      return next == null || !next.isAfter(DateTime.now());
    }).length;
    final openMistakes = mistakes
        .where((mistake) => mistake.mastery < 80)
        .length;
    final openTasks = tasks.where((task) => !task.completed).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        _SubjectHero(subject: subject, mastery: mastery),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.65,
          children: [
            _MetricCard(
              title: 'هذه السنة الدراسية',
              value: _hours(academicMinutes),
              icon: Icons.calendar_month_rounded,
              subtitle: 'تراكمي من بداية السنة',
            ),
            _MetricCard(
              title: 'إجمالي الدراسة',
              value: _hours(totalMinutes),
              icon: Icons.timer_outlined,
              subtitle: 'كل الجلسات المسجلة',
            ),
            _MetricCard(
              title: 'الدروس',
              value: lessons.length.toString(),
              icon: Icons.menu_book_outlined,
              subtitle: 'المادة كاملة',
            ),
            _MetricCard(
              title: 'الامتحانات',
              value: papers.length.toString(),
              icon: Icons.assignment_outlined,
              subtitle: 'مرتبطة بالمادة',
            ),
            _MetricCard(
              title: 'دقة الامتحانات',
              value: examAccuracy == null ? '—' : examAccuracy.toString() + '%',
              icon: Icons.analytics_outlined,
              subtitle: answered == 0
                  ? 'لا توجد إجابات مكتملة'
                  : correct.toString() +
                        ' من ' +
                        answered.toString() +
                        ' صحيحة',
            ),
            _MetricCard(
              title: 'الأخطاء المفتوحة',
              value: openMistakes.toString(),
              icon: Icons.error_outline_rounded,
              subtitle: 'تحتاج إعادة تدريب',
            ),
            _MetricCard(
              title: 'المراجعات المستحقة',
              value: dueCards.toString(),
              icon: Icons.replay_rounded,
              subtitle: 'بطاقات اليوم',
            ),
            _MetricCard(
              title: 'المهام المفتوحة',
              value: openTasks.toString(),
              icon: Icons.task_alt_rounded,
              subtitle: 'تحتاج إنجاز',
            ),
            _MetricCard(
              title: 'الملاحظات والقوانين',
              value: (notes.length + formulas.length).toString(),
              icon: Icons.sticky_note_2_outlined,
              subtitle: documents.isEmpty
                  ? 'لا توجد ملفات بعد'
                  : documents.length.toString() + ' ملف منهاج',
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.route_rounded),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'مسار المادة',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                    ),
                    Text(
                      mastery.toString() + '%',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(value: mastery / 100),
                ),
                const SizedBox(height: 10),
                const Text(
                  'نتيجة الامتحانات والأخطاء مرتبطة بالدروس، وتدخل الأخطاء تلقائياً في دورة المراجعة.',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _RecentStudy(subjectId: subject.id),
        const SizedBox(height: 10),
        _RecentExams(subjectId: subject.id),
      ],
    );
  }

  static String _hours(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (hours == 0) return rest.toString() + ' د';
    return hours.toString() + 'س ' + rest.toString() + 'د';
  }
}

class _SubjectHero extends StatelessWidget {
  const _SubjectHero({required this.subject, required this.mastery});

  final Subject subject;
  final int mastery;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [scheme.primary, scheme.secondary]),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          const BacProBrandMark(size: 58),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subject.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'إتقان ' +
                      mastery.toString() +
                      '% • الهدف ' +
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
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.subtitle,
  });

  final String title;
  final String value;
  final IconData icon;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const Spacer(),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _Lessons extends ConsumerWidget {
  const _Lessons({required this.subjectId});

  final int subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lessons = ref.watch(subjectLessonsProvider(subjectId));
    return lessons.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('تعذر تحميل الدروس: $error')),
      data: (items) {
        if (items.isEmpty) {
          return const Center(
            child: Text('لا توجد دروس بعد. استخدم زر إضافة.'),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final lesson = items[index];
            return _LessonCard(
              lesson: lesson,
              onTap: () => context.push(
                '/subjects/' +
                    subjectId.toString() +
                    '/lessons/' +
                    lesson.id.toString(),
              ),
            );
          },
        );
      },
    );
  }
}

class _LessonCard extends ConsumerWidget {
  const _LessonCard({required this.lesson, required this.onTap});

  final Lesson lesson;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final examQuestions =
        ref.watch(lessonExamQuestionsProvider(lesson.id)).value ??
        const <ExamQuestion>[];
    final mistakes =
        ref.watch(lessonMistakesProvider(lesson.id)).value ?? const <Mistake>[];
    final sessions =
        ref.watch(lessonStudySessionsProvider(lesson.id)).value ??
        const <StudySession>[];
    final minutes = sessions
        .where((session) => session.isFocusSession)
        .fold<int>(0, (sum, session) => sum + session.durationMinutes);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.menu_book_outlined),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      lesson.title,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                  Text(lesson.mastery.toString() + '%'),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: lesson.mastery / 100),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _MiniChip(
                    icon: Icons.timer_outlined,
                    text: _Overview._hours(minutes),
                  ),
                  _MiniChip(
                    icon: Icons.assignment_outlined,
                    text: examQuestions.length.toString() + ' سؤال امتحاني',
                  ),
                  _MiniChip(
                    icon: Icons.error_outline_rounded,
                    text:
                        mistakes
                            .where((m) => m.mastery < 80)
                            .length
                            .toString() +
                        ' أخطاء',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tasks extends ConsumerWidget {
  const _Tasks({required this.subjectId});

  final int subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(subjectTasksProvider(subjectId));
    return tasks.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('تعذر تحميل المهام: $error')),
      data: (items) {
        if (items.isEmpty) {
          return const Center(child: Text('لا توجد مهام لهذه المادة.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final task = items[index];
            return Card(
              child: CheckboxListTile(
                value: task.completed,
                onChanged: task.completed
                    ? null
                    : (_) => ref
                          .read(databaseActionsProvider)
                          .completeTask(task.id),
                title: Text(task.title),
                subtitle: Text(
                  task.estimatedMinutes.toString() +
                      ' دقيقة • أولوية ' +
                      task.priority.toString(),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _Review extends ConsumerWidget {
  const _Review({required this.subjectId});

  final int subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards =
        ref.watch(subjectFlashcardsProvider(subjectId)).value ??
        const <Flashcard>[];
    final mistakes =
        ref.watch(subjectMistakesProvider(subjectId)).value ??
        const <Mistake>[];
    final now = DateTime.now();
    final dueCards = cards.where((card) {
      final next = card.nextReviewAt;
      return next == null || !next.isAfter(now);
    }).toList();
    final dueMistakes = mistakes
        .where(
          (mistake) =>
              mistake.nextReviewAt == null ||
              !mistake.nextReviewAt!.isAfter(now),
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        _SectionHeader(
          icon: Icons.replay_rounded,
          title: 'مراجعة المادة',
          subtitle:
              dueCards.length.toString() +
              ' بطاقات و ' +
              dueMistakes.length.toString() +
              ' أخطاء مستحقة',
        ),
        if (dueCards.isEmpty && dueMistakes.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.check_circle_outline),
              title: Text('لا توجد مراجعات مستحقة الآن.'),
            ),
          ),
        ...dueCards
            .take(20)
            .map(
              (card) => Card(
                child: ListTile(
                  leading: const Icon(Icons.style_outlined),
                  title: Text(card.front),
                  subtitle: Text(
                    card.tags.isEmpty ? 'بطاقة مراجعة' : card.tags,
                  ),
                ),
              ),
            ),
        const SizedBox(height: 12),
        ...dueMistakes
            .take(20)
            .map(
              (mistake) => Card(
                child: ListTile(
                  leading: const Icon(Icons.error_outline_rounded),
                  title: Text(
                    mistake.note?.isNotEmpty == true
                        ? mistake.note!
                        : 'خطأ يحتاج إعادة تدريب',
                  ),
                  subtitle: Text(
                    'الإتقان ' +
                        mistake.mastery.toString() +
                        '% • ' +
                        mistake.category,
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _Exams extends ConsumerWidget {
  const _Exams({required this.subjectId});

  final int subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final papers = ref.watch(subjectExamPapersProvider(subjectId));
    final attempts =
        ref.watch(subjectExamAttemptsProvider(subjectId)).value ??
        const <ExamAttempt>[];
    return papers.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('تعذر تحميل الامتحانات: $error')),
      data: (items) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.assignment_rounded),
                title: const Text('امتحانات هذه المادة'),
                subtitle: Text(
                  items.length.toString() +
                      ' ورقة • ' +
                      attempts
                          .where((attempt) => attempt.finishedAt != null)
                          .length
                          .toString() +
                      ' محاولات مكتملة',
                ),
                trailing: IconButton(
                  tooltip: 'فتح الامتحانات',
                  onPressed: () =>
                      context.push('/exams?subjectId=' + subjectId.toString()),
                  icon: const Icon(Icons.open_in_new_rounded),
                ),
              ),
            ),
            if (items.isEmpty)
              const Card(
                child: ListTile(
                  title: Text('لا توجد أوراق امتحانية مرتبطة بالمادة بعد.'),
                  subtitle: Text(
                    'عند استيراد امتحان وربطه بالمادة سيظهر هنا تلقائياً.',
                  ),
                ),
              ),
            ...items.map(
              (paper) => Card(
                child: ListTile(
                  leading: const Icon(Icons.assignment_outlined),
                  title: Text(paper.title),
                  subtitle: Text(
                    paper.year.toString() +
                        ' • ' +
                        paper.branch +
                        ' • ' +
                        paper.session,
                  ),
                  trailing: const Icon(Icons.play_circle_outline),
                  onTap: () =>
                      context.push('/exams?subjectId=' + subjectId.toString()),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _NotesAndFormulas extends ConsumerWidget {
  const _NotesAndFormulas({required this.subjectId});

  final int subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes =
        ref.watch(subjectNotesProvider(subjectId)).value ?? const <Note>[];
    final formulas =
        ref.watch(subjectFormulasProvider(subjectId)).value ??
        const <Formula>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        _SectionHeader(
          icon: Icons.sticky_note_2_outlined,
          title: 'ملاحظات المادة',
          subtitle: notes.length.toString() + ' ملاحظة',
        ),
        ...notes.map(
          (note) => Card(
            child: ListTile(
              leading: const Icon(Icons.sticky_note_2_outlined),
              title: Text(note.title),
              subtitle: Text(note.content),
            ),
          ),
        ),
        if (notes.isEmpty)
          const Card(child: ListTile(title: Text('لا توجد ملاحظات بعد.'))),
        const SizedBox(height: 14),
        _SectionHeader(
          icon: Icons.functions_rounded,
          title: 'القوانين والصيغ',
          subtitle: formulas.length.toString() + ' قانون',
        ),
        ...formulas.map(
          (formula) => Card(
            child: ListTile(
              leading: const Icon(Icons.functions_rounded),
              title: Text(formula.name),
              subtitle: Text(
                formula.expression +
                    (formula.description?.isNotEmpty == true
                        ? '\n' + formula.description!
                        : ''),
              ),
            ),
          ),
        ),
        if (formulas.isEmpty)
          const Card(child: ListTile(title: Text('لا توجد قوانين بعد.'))),
      ],
    );
  }
}

class _Mistakes extends ConsumerWidget {
  const _Mistakes({required this.subjectId});

  final int subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mistakes = ref.watch(subjectMistakesProvider(subjectId));
    final lessons =
        ref.watch(subjectLessonsProvider(subjectId)).value ?? const <Lesson>[];
    final lessonNames = {for (final lesson in lessons) lesson.id: lesson.title};

    return mistakes.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('تعذر تحميل الأخطاء: $error')),
      data: (items) {
        final open = items.where((mistake) => mistake.mastery < 80).toList();
        if (items.isEmpty) {
          return const Center(child: Text('لم تسجل أخطاء لهذه المادة بعد.'));
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: const Text('دفتر أخطاء المادة'),
                subtitle: Text(
                  open.length.toString() +
                      ' أخطاء مفتوحة من ' +
                      items.length.toString() +
                      ' إجمالي الأخطاء',
                ),
              ),
            ),
            ...items.map(
              (mistake) => Card(
                child: ListTile(
                  leading: Icon(
                    mistake.mastery < 80
                        ? Icons.error_outline_rounded
                        : Icons.check_circle_outline,
                  ),
                  title: Text(
                    mistake.note?.isNotEmpty == true
                        ? mistake.note!
                        : 'خطأ في سؤال امتحاني أو تدريبي',
                  ),
                  subtitle: Text(
                    (mistake.lessonId == null
                            ? 'غير مرتبط بدرس'
                            : 'الدرس: ' +
                                  (lessonNames[mistake.lessonId] ??
                                      'غير معروف')) +
                        '\nالتصنيف: ' +
                        mistake.category +
                        ' • الإتقان: ' +
                        mistake.mastery.toString() +
                        '%',
                  ),
                  trailing: Text(mistake.repetitions.toString() + '×'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RecentStudy extends ConsumerWidget {
  const _RecentStudy({required this.subjectId});

  final int subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions =
        ref.watch(subjectStudySessionsProvider(subjectId)).value ??
        const <StudySession>[];
    return Card(
      child: Column(
        children: [
          const ListTile(
            leading: Icon(Icons.history_rounded),
            title: Text('آخر جلسات الدراسة'),
          ),
          if (sessions.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text('لم تسجل جلسات لهذه المادة بعد.'),
              ),
            ),
          ...sessions
              .take(5)
              .map(
                (session) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.timer_outlined),
                  title: Text(session.durationMinutes.toString() + ' دقيقة'),
                  subtitle: Text(
                    session.sessionType + ' • ' + _date(session.startedAt),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  static String _date(DateTime value) =>
      value.year.toString() +
      '-' +
      value.month.toString().padLeft(2, '0') +
      '-' +
      value.day.toString().padLeft(2, '0');
}

class _RecentExams extends ConsumerWidget {
  const _RecentExams({required this.subjectId});

  final int subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attempts =
        ref.watch(subjectExamAttemptsProvider(subjectId)).value ??
        const <ExamAttempt>[];
    return Card(
      child: Column(
        children: [
          const ListTile(
            leading: Icon(Icons.assessment_outlined),
            title: Text('آخر نتائج الامتحانات'),
          ),
          if (attempts.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text('لا توجد محاولات امتحان لهذه المادة بعد.'),
              ),
            ),
          ...attempts
              .take(5)
              .map(
                (attempt) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.assignment_turned_in_outlined),
                  title: Text(attempt.title),
                  subtitle: Text(
                    attempt.correctQuestions.toString() +
                        ' / ' +
                        attempt.totalQuestions.toString() +
                        ' • ' +
                        (attempt.finishedAt == null ? 'غير مكتمل' : 'مكتمل'),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w900),
            ),
          ),
          Text(subtitle),
        ],
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 16),
      label: Text(text),
      visualDensity: VisualDensity.compact,
    );
  }
}
