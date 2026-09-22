import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/ai/ai_engine_provider.dart';
import '../../database/app_database.dart';
import '../../database/database_provider.dart';
import '../../database/database_repositories.dart';
import '../curriculum/curriculum_retrieval_service.dart';

class AIScreen extends ConsumerStatefulWidget {
  const AIScreen({super.key});

  @override
  ConsumerState<AIScreen> createState() => _AIScreenState();
}

class _AIScreenState extends ConsumerState<AIScreen> {
  final _input = TextEditingController();
  String _output = '';
  bool _busy = false;
  int? _subjectId;
  List<CurriculumHit> _sources = const [];

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _restoreModel() async {
    try {
      final loaded = await ref.read(localLLMServiceProvider).loadStoredModel();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            loaded
                ? 'تمت استعادة النموذج المحلي.'
                : 'لا يوجد نموذج محفوظ على الجهاز.',
          ),
        ),
      );
      setState(() {});
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('فشل استعادة النموذج: $error')));
    }
  }

  Future<void> _pickModel() async {
    try {
      final path = await ref.read(localLLMServiceProvider).pickModel();
      if (!mounted || path == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم تحميل نموذج الذكاء الاصطناعي محلياً.'),
        ),
      );
      setState(() {});
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('فشل تحميل النموذج: $error')));
    }
  }

  Future<void> _askCurriculum() async {
    final question = _input.text.trim();
    if (question.isEmpty) return;
    setState(() {
      _busy = true;
      _output = '';
      _sources = const [];
    });
    try {
      final hits = await CurriculumRetrievalService(ref.read(databaseProvider))
          .search(question, subjectId: _subjectId);
      if (hits.isEmpty) {
        if (!mounted) return;
        setState(() {
          _output = 'لم أجد مقتطفات مطابقة في المصادر المستوردة. أضف المنهاج أولاً أو جرّب صياغة السؤال بكلمات موجودة في الدرس.';
        });
        return;
      }
      final context = CurriculumRetrievalService(ref.read(databaseProvider))
          .buildContext(hits);
      final answer = await ref
          .read(localAIEngineProvider)
          .answerFromCurriculum(question, context);
      if (!mounted) return;
      setState(() {
        _output = answer;
        _sources = hits;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _output = 'تعذر الإجابة من المنهاج: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(Future<String> Function(String) action) async {
    final input = _input.text.trim();
    if (input.isEmpty) return;
    setState(() {
      _busy = true;
      _output = '';
    });
    try {
      final result = await action(input);
      if (!mounted) return;
      setState(() => _output = result);
    } catch (error) {
      if (!mounted) return;
      setState(() => _output = 'تعذر تشغيل الذكاء الاصطناعي: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _generateAndSaveQuestions() async {
    final input = _input.text.trim();
    if (input.isEmpty) return;
    setState(() {
      _busy = true;
      _output = '';
    });
    try {
      final items = await ref
          .read(localAIEngineProvider)
          .generateQuestionsStructured(input);
      var saved = 0;
      final actions = ref.read(databaseActionsProvider);
      for (final item in items) {
        await actions.addQuestion(
          question: item['question'] as String,
          answer: item['answer'] as String,
          subjectId: _subjectId,
          explanation: item['explanation'] as String?,
          source: 'AI محلي',
          optionsJson: jsonEncode(item['options']),
          difficulty: item['difficulty'] as int,
        );
        saved++;
      }
      if (mounted)
        setState(
          () => _output = 'تم توليد وحفظ $saved أسئلة حقيقية في بنك الأسئلة.',
        );
    } catch (error) {
      if (mounted) setState(() => _output = 'لم يتم حفظ أي سؤال: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _generateAndSaveFlashcards() async {
    final input = _input.text.trim();
    if (input.isEmpty) return;
    setState(() {
      _busy = true;
      _output = '';
    });
    try {
      final items = await ref
          .read(localAIEngineProvider)
          .generateFlashcardsStructured(input);
      var saved = 0;
      final actions = ref.read(databaseActionsProvider);
      for (final item in items) {
        await actions.addFlashcard(
          front: item['front'] as String,
          back: item['back'] as String,
          subjectId: _subjectId,
          tags: item['tags'] as String,
          difficulty: item['difficulty'] as int,
        );
        saved++;
      }
      if (mounted)
        setState(() => _output = 'تم توليد وحفظ $saved بطاقات مراجعة حقيقية.');
    } catch (error) {
      if (mounted) setState(() => _output = 'لم يتم حفظ أي بطاقة: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final llm = ref.watch(localLLMServiceProvider);
    final engine = ref.watch(localAIEngineProvider);
    final subjects = ref.watch(subjectsProvider).value ?? const <Subject>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('الذكاء الاصطناعي المحلي'),
        actions: [
          IconButton(
            onPressed: _pickModel,
            icon: const Icon(Icons.upload_file),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: CircleAvatar(
                child: Icon(
                  llm.isLoaded ? Icons.check : Icons.psychology_outlined,
                ),
              ),
              title: Text(
                llm.isLoaded
                    ? 'النموذج محمّل ويعمل محلياً'
                    : 'لا يوجد نموذج محمّل',
              ),
              subtitle: const Text(
                'اختر ملف GGUF من هاتفك. لا يحتاج التشغيل إلى إنترنت.',
              ),
              trailing: Wrap(
                spacing: 6,
                children: [
                  OutlinedButton(
                    onPressed: _busy ? null : _restoreModel,
                    child: const Text('استعادة'),
                  ),
                  FilledButton(
                    onPressed: _busy ? null : _pickModel,
                    child: const Text('اختيار'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<int?>(
            initialValue: _subjectId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'تقييد سؤال المنهاج بالمادة (اختياري)',
            ),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('كل المصادر'),
              ),
              ...subjects.map(
                (s) => DropdownMenuItem<int?>(value: s.id, child: Text(s.name)),
              ),
            ],
            onChanged: _busy
                ? null
                : (value) => setState(() => _subjectId = value),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _input,
            minLines: 6,
            maxLines: 12,
            textDirection: TextDirection.rtl,
            decoration: const InputDecoration(
              labelText: 'المحتوى أو السؤال',
              hintText: 'ضع درساً أو سؤالاً أو خطأ تريد شرحه...',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy || !llm.isLoaded ? null : _askCurriculum,
            icon: const Icon(Icons.menu_book_rounded),
            label: const Text('اسأل المنهاج'),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _busy || !llm.isLoaded
                    ? null
                    : () => _run(engine.summarize),
                icon: const Icon(Icons.summarize),
                label: const Text('تلخيص'),
              ),
              OutlinedButton.icon(
                onPressed: _busy || !llm.isLoaded
                    ? null
                    : _generateAndSaveQuestions,
                icon: const Icon(Icons.quiz_outlined),
                label: const Text('أسئلة'),
              ),
              OutlinedButton.icon(
                onPressed: _busy || !llm.isLoaded
                    ? null
                    : _generateAndSaveFlashcards,
                icon: const Icon(Icons.style_outlined),
                label: const Text('بطاقات'),
              ),
              OutlinedButton.icon(
                onPressed: _busy || !llm.isLoaded
                    ? null
                    : () => _run(engine.explainMistake),
                icon: const Icon(Icons.error_outline),
                label: const Text('شرح خطأ'),
              ),
            ],
          ),
          if (_busy) ...[
            const SizedBox(height: 20),
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
            const Text('جاري التفكير محلياً...'),
          ],
          if (_output.isNotEmpty) ...[
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: SelectableText(
                  _output,
                  textDirection: TextDirection.rtl,
                ),
              ),
            ),
          ],
          if (_sources.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'المصادر المستخدمة',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ..._sources.map(
                      (s) => Text('• ${s.title} — الصفحة ${s.pageNumber}'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
