import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/ai/ai_engine_provider.dart';

class AIScreen extends ConsumerStatefulWidget {
  const AIScreen({super.key});

  @override
  ConsumerState<AIScreen> createState() => _AIScreenState();
}

class _AIScreenState extends ConsumerState<AIScreen> {
  final _input = TextEditingController();
  String _output = '';
  bool _busy = false;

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

  @override
  Widget build(BuildContext context) {
    final llm = ref.watch(localLLMServiceProvider);
    final engine = ref.watch(localAIEngineProvider);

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
                    : () => _run(engine.generateQuestions),
                icon: const Icon(Icons.quiz_outlined),
                label: const Text('أسئلة'),
              ),
              OutlinedButton.icon(
                onPressed: _busy || !llm.isLoaded
                    ? null
                    : () => _run(engine.generateFlashcards),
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
        ],
      ),
    );
  }
}
