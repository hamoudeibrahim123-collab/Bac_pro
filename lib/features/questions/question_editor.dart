import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/database_repositories.dart';
import 'questions_repository.dart';

class QuestionEditorResult {
  const QuestionEditorResult({
    required this.question,
    required this.answer,
    required this.subjectId,
    required this.lessonId,
    required this.difficulty,
    this.optionsJson,
    this.explanation,
    this.source,
  });

  final String question;
  final String answer;
  final int? subjectId;
  final int? lessonId;
  final int difficulty;
  final String? optionsJson;
  final String? explanation;
  final String? source;
}

Future<QuestionEditorResult?> showQuestionEditor(
  BuildContext context,
  WidgetRef ref, {
  Question? initial,
}) async {
  final question = TextEditingController(text: initial?.question ?? '');
  final answer = TextEditingController(text: initial?.answer ?? '');
  final explanation = TextEditingController(text: initial?.explanation ?? '');
  final source = TextEditingController(text: initial?.source ?? '');
  final rawOptions = TextEditingController(
    text: _options(initial?.optionsJson).join(' | '),
  );
  var subjectId = initial?.subjectId;
  var lessonId = initial?.lessonId;
  var difficulty = initial?.difficulty ?? 2;

  final subjects = ref.read(subjectsProvider).value ?? const <Subject>[];
  final lessons = ref.read(lessonsProvider).value ?? const <Lesson>[];

  final result = await showDialog<QuestionEditorResult>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) {
        final availableLessons = lessons
            .where((l) => subjectId == null || l.subjectId == subjectId)
            .toList();
        if (lessonId != null &&
            !availableLessons.any((lesson) => lesson.id == lessonId)) {
          lessonId = null;
        }

        return AlertDialog(
          title: Text(initial == null ? 'إضافة سؤال' : 'تعديل السؤال'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: question,
                    maxLines: 3,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(labelText: 'السؤال'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: answer,
                    maxLines: 2,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      labelText: 'الإجابة الصحيحة',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: subjectId,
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
                    onChanged: (value) => setState(() {
                      subjectId = value;
                      lessonId = null;
                    }),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: lessonId,
                    decoration: const InputDecoration(labelText: 'الدرس'),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('بدون درس'),
                      ),
                      ...availableLessons.map(
                        (l) => DropdownMenuItem<int?>(
                          value: l.id,
                          child: Text(l.title),
                        ),
                      ),
                    ],
                    onChanged: (value) => setState(() => lessonId = value),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: difficulty.clamp(1, 3),
                    decoration: const InputDecoration(labelText: 'الصعوبة'),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('سهل')),
                      DropdownMenuItem(value: 2, child: Text('متوسط')),
                      DropdownMenuItem(value: 3, child: Text('صعب')),
                    ],
                    onChanged: (value) =>
                        setState(() => difficulty = value ?? 2),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: rawOptions,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      labelText: 'خيارات الاختيار من متعدد',
                      hintText: 'خيار 1 | خيار 2 | خيار 3 | خيار 4',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: explanation,
                    maxLines: 2,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(labelText: 'شرح الإجابة'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: source,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(labelText: 'المصدر'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                final q = question.text.trim();
                final a = answer.text.trim();
                if (q.isEmpty || a.isEmpty) return;
                final optionList = rawOptions.text
                    .split('|')
                    .map((e) => e.trim())
                    .where((e) => e.isNotEmpty)
                    .toList();
                Navigator.pop(
                  dialogContext,
                  QuestionEditorResult(
                    question: q,
                    answer: a,
                    subjectId: subjectId,
                    lessonId: lessonId,
                    difficulty: difficulty,
                    optionsJson: optionList.isEmpty
                        ? null
                        : jsonEncode(optionList),
                    explanation: explanation.text.trim().isEmpty
                        ? null
                        : explanation.text.trim(),
                    source: source.text.trim().isEmpty
                        ? null
                        : source.text.trim(),
                  ),
                );
              },
              child: const Text('حفظ'),
            ),
          ],
        );
      },
    ),
  );

  question.dispose();
  answer.dispose();
  explanation.dispose();
  source.dispose();
  rawOptions.dispose();
  return result;
}

List<String> _options(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return decoded.map((e) => e.toString()).toList();
  } catch (_) {
    return const [];
  }
}
