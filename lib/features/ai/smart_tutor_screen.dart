import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';

import '../../core/services/ai/ai_engine_provider.dart';
import '../../core/services/ai/web_search_service.dart';
import '../../core/services/ai/student_learning_memory.dart';
import '../../database/database_provider.dart';
import '../../core/services/branch_scoped_repositories.dart';
import '../../core/services/ai/voice_tutor_service.dart';
import '../../core/services/ai/image_solution_service.dart';
import '../curriculum/curriculum_retrieval_service.dart';

import '../../core/widgets/bac_pro_brand_mark.dart';

class SmartTutorScreen extends ConsumerStatefulWidget {
  const SmartTutorScreen({super.key, this.initialQuestion});

  final String? initialQuestion;

  @override
  ConsumerState<SmartTutorScreen> createState() => _SmartTutorScreenState();
}

class _SmartTutorScreenState extends ConsumerState<SmartTutorScreen> {
  final _q = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    final initial = widget.initialQuestion?.trim();
    if (initial != null && initial.isNotEmpty) _q.text = initial;
  }

  String _answer = '';
  String _status = '';
  bool _loading = false;
  bool _voiceListening = false;
  final VoiceTutorService _voice = VoiceTutorService();
  final ImageSolutionService _imageSolution = const ImageSolutionService();
  List<CurriculumHit> _localSources = const [];
  List<WebSearchResult> _webSources = const [];

  @override
  void dispose() {
    _q.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<bool> _ensureModel() async {
    final llm = ref.read(localLLMServiceProvider);
    if (llm.isLoaded) return true;

    setState(() {
      _loading = true;
      _status = 'جاري تجهيز المعلّم المحلي...';
    });

    try {
      if (await llm.loadAnyStoredModel()) {
        return llm.isLoaded;
      }

      await llm.downloadRecommendedModel(
        onProgress: (progress) {
          if (!mounted) return;
          setState(
            () => _status =
                'تنزيل نموذج المعلّم: ' +
                (progress * 100).toStringAsFixed(0) +
                '%',
          );
        },
      );
      return llm.isLoaded;
    } catch (error) {
      if (mounted) {
        setState(
          () => _answer =
              'تعذر تجهيز الذكاء المحلي. افتح «المختبر الذكي» لاختيار نموذج GGUF يدوياً.\n\n' +
              error.toString(),
        );
      }
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          if (_answer.isEmpty) _status = '';
        });
      }
    }
  }

  Future<void> ask() async {
    final text = _q.text.trim();
    if (text.isEmpty || _loading) return;
    if (!await _ensureModel()) return;

    setState(() {
      _loading = true;
      _status = 'جاري البحث في المنهاج...';
      _answer = '';
      _localSources = const [];
      _webSources = const [];
    });

    try {
      final lessons = await ref.read(branchLessonsProvider.future);
      final mistakes = await ref.read(branchMistakesProvider.future);
      final attempts = await ref.read(branchExamAttemptsProvider.future);
      final db = ref.read(databaseProvider);
      await StudentLearningMemory.save(
        lessons: lessons,
        mistakes: mistakes,
        attempts: attempts,
      );
      final learningMemory = await StudentLearningMemory.context();
      final retrieval = CurriculumRetrievalService(db);
      final found = await retrieval.search(text, limit: 8);

      if (found.isNotEmpty) {
        setState(
          () => _status =
              'وجدت ' + found.length.toString() + ' مصادر محلية. جاري الشرح...',
        );
        final result = await ref
            .read(localAIEngineProvider)
            .answerFromCurriculum(
              text,
              learningMemory + '\n\n' + retrieval.buildContext(found),
              onToken: (token) {
                if (mounted) setState(() => _answer += token);
              },
            );
        if (!mounted) return;
        setState(() {
          _answer = result;
          _localSources = found;
        });
      } else {
        setState(
          () => _status =
              'لا توجد مطابقة محلية. جاري البحث في المصادر الموثوقة...',
        );

        final web = WebSearchService();
        try {
          final response = await web.search(text, count: 6);
          if (response.results.isEmpty) {
            setState(() {
              _answer = response.configured
                  ? 'لم أجد مصدراً موثوقاً كافياً للإجابة. لن أخمّن.'
                  : 'لم أجد الإجابة محلياً، والبحث الويب غير مهيأ على الخادم.';
            });
          } else {
            final context = response.results
                .map(
                  (source) =>
                      '[' +
                      source.title +
                      '] ' +
                      source.url +
                      '\n' +
                      source.snippet,
                )
                .join('\n\n');

            setState(
              () => _status =
                  'وجدت مصادر موثوقة. جاري تركيب الإجابة التعليمية...',
            );

            final result = await ref
                .read(localAIEngineProvider)
                .answerFromCurriculum(
                  text,
                  'حالة الطالب التعليمية:\n' +
                      learningMemory +
                      '\n\nاستخدم الأدلة التالية فقط من مصادر موثوقة مفلترة. إذا لم تكفِ، قل إن المعلومات غير كافية.\n\n' +
                      context,
                  onToken: (token) {
                    if (mounted) setState(() => _answer += token);
                  },
                );

            if (!mounted) return;
            setState(() {
              _answer = result;
              _webSources = response.results;
            });
          }
        } finally {
          web.dispose();
        }
      }

      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.animateTo(
              _scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            );
          }
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _answer = 'حدث خطأ أثناء تشغيل المعلّم: ' + error.toString(),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _status = '';
        });
      }
    }
  }

  Future<void> toggleVoice() async {
    if (_voiceListening) {
      await _voice.stopListening();
      if (mounted) setState(() => _voiceListening = false);
      return;
    }
    final started = await _voice.listen(
      onResult: (text, finalResult) {
        if (!mounted || text.trim().isEmpty) return;
        setState(() => _q.text = text);
        if (finalResult && text.trim().isNotEmpty && !_loading) {
          unawaited(ask());
        }
      },
      onStatus: (_) {},
    );
    if (mounted) setState(() => _voiceListening = started);
  }

  Future<void> speakAnswer() async {
    if (_answer.trim().isEmpty) return;
    await _voice.speak(_answer);
  }

  Future<void> _readImageQuestion() async {
    if (_loading) return;
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg', 'webp'],
    );
    final path = result?.single.path;
    if (path == null) return;
    try {
      final text = await _imageSolution.extractText(path);
      if (!mounted) return;
      if (text.isEmpty) {
        setState(() => _status = 'لم أجد نصاً قابلاً للقراءة في الصورة.');
        return;
      }
      setState(() {
        _q.text = text;
        _status = 'تم استخراج النص من الصورة. يمكنك تعديله ثم إرساله للمعلّم.';
      });
    } catch (error) {
      if (mounted) {
        setState(() => _status = 'تعذر قراءة الصورة: ' + error.toString());
      }
    }
  }

  Future<void> stop() async {
    try {
      await ref.read(localAIEngineProvider).stop();
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _status = 'تم إيقاف التوليد.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final llm = ref.watch(localLLMServiceProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.all(8),
          child: BacProBrandMark(size: 40),
        ),
        title: const Text('المعلّم الذكي'),
        actions: [
          if (_loading)
            IconButton(
              onPressed: stop,
              icon: const Icon(Icons.stop_circle_outlined),
              tooltip: 'إيقاف',
            ),
        ],
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    child: Icon(
                      llm.isLoaded ? Icons.school : Icons.download_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          llm.isLoaded
                              ? 'المعلّم جاهز'
                              : 'سيتم تجهيز النموذج عند أول سؤال',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'المنهاج المحلي أولاً، ثم الويب الموثوق عند الحاجة، ثم شرح نهائي بالنموذج المحلي.',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_status.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_status),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: llm.isDownloading && llm.downloadProgress > 0
                          ? llm.downloadProgress
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _q,
            minLines: 3,
            maxLines: 7,
            textDirection: TextDirection.rtl,
            decoration: const InputDecoration(
              labelText: 'اسأل المعلّم',
              hintText: 'اشرح لي درساً أو قانوناً أو سؤالاً لم أفهمه...',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.help_outline_rounded),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.lightbulb_outline, size: 18),
                label: const Text('اشرح ببساطة'),
                onPressed: _loading
                    ? null
                    : () => _q.text =
                          'اشرح لي هذا الموضوع ببساطة ثم أعطني مثالاً.',
              ),
              ActionChip(
                avatar: const Icon(Icons.rule, size: 18),
                label: const Text('خطوات الحل'),
                onPressed: _loading
                    ? null
                    : () => _q.text =
                          'أعطني خطوات الحل والقاعدة التي يجب تذكرها.',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _loading ? null : toggleVoice,
                icon: Icon(_voiceListening ? Icons.mic_off : Icons.mic),
                label: Text(_voiceListening ? 'إيقاف الصوت' : 'اسأل صوتياً'),
              ),
              OutlinedButton.icon(
                onPressed: _loading ? null : _readImageQuestion,
                icon: const Icon(Icons.image_search_outlined),
                label: const Text('اقرأ صورة'),
              ),
              OutlinedButton.icon(
                onPressed: _answer.isEmpty ? null : speakAnswer,
                icon: const Icon(Icons.volume_up_outlined),
                label: const Text('اقرأ الجواب'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _loading ? null : ask,
            icon: const Icon(Icons.send_rounded),
            label: const Text('اسأل المعلّم'),
          ),
          if (_answer.isNotEmpty) ...[
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: SelectableText(
                  _answer,
                  textDirection: TextDirection.rtl,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(height: 1.75),
                ),
              ),
            ),
          ],
          if (_localSources.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SourcesCard(
              title: 'مصادر المنهاج المستخدمة',
              children: _localSources.map(
                (source) => Text(
                  source.title + ' • الصفحة ' + source.pageNumber.toString(),
                ),
              ),
            ),
          ],
          if (_webSources.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SourcesCard(
              title: 'مصادر الويب الموثوقة المستخدمة',
              children: _webSources.map(
                (source) => Text(
                  source.title + '\n' + source.source + '\n' + source.url,
                  textDirection: TextDirection.ltr,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SourcesCard extends StatelessWidget {
  const _SourcesCard({required this.title, required this.children});

  final String title;
  final Iterable<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...children.map(
              (child) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
