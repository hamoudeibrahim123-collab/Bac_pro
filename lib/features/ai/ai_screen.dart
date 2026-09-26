import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/ai/ai_engine_provider.dart';
import '../../database/app_database.dart';
import '../../database/database_provider.dart';
import '../../database/database_repositories.dart';
import '../curriculum/curriculum_retrieval_service.dart';
import '../subjects/subjects_screen.dart' as subjects_ui;

class AIScreen extends ConsumerStatefulWidget {
  const AIScreen({super.key, this.initialSubjectId, this.initialLessonId});
  final int? initialSubjectId;
  final int? initialLessonId;

  @override
  ConsumerState<AIScreen> createState() => _AIScreenState();
}

class _AIScreenState extends ConsumerState<AIScreen> {
  @override
  void initState() {
    super.initState();
    _subjectId = widget.initialSubjectId;
    _lessonId = widget.initialLessonId;
  }

  final _input = TextEditingController();
  String _output = '';
  String _status = '';
  bool _busy = false;
  int? _subjectId;
  int? _lessonId;
  List<CurriculumHit> _sources = const [];

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<bool> _ensureModel() async {
    final llm = ref.read(localLLMServiceProvider);
    if (llm.isLoaded) return true;

    setState(() {
      _busy = true;
      _status = 'جاري تجهيز نموذج الذكاء المحلي...';
      _output = '';
    });

    try {
      if (await llm.loadAnyStoredModel()) {
        return llm.isLoaded;
      }

      await llm.downloadRecommendedModel(
        onProgress: (progress) {
          if (!mounted) return;
          setState(() {
            _status =
                'جاري تنزيل النموذج المجاني: ' +
                (progress * 100).toStringAsFixed(0) +
                '%';
          });
        },
      );
      return llm.isLoaded;
    } catch (error) {
      if (mounted) {
        setState(() {
          _output =
              'تعذر تجهيز النموذج. يمكنك إعادة المحاولة أو اختيار ملف GGUF متوافق من هاتفك.\n\n' +
              error.toString();
        });
      }
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          if (_output.isEmpty) _status = '';
        });
      }
    }
  }

  Future<void> _restoreModel() async {
    final llm = ref.read(localLLMServiceProvider);
    setState(() {
      _busy = true;
      _status = 'جاري فتح النموذج المحفوظ...';
    });

    try {
      final loaded = await llm.loadAnyStoredModel();
      if (!mounted) return;
      setState(() {
        _status = loaded
            ? 'النموذج جاهز. يمكنك البدء.'
            : 'لا يوجد نموذج محفوظ. استخدم «تجهيز النموذج».';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _status = 'فشل تحميل النموذج: ' + error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _downloadBalanced() async {
    final llm = ref.read(localLLMServiceProvider);
    setState(() {
      _busy = true;
      _status = 'جاري تنزيل النموذج المتوازن (4B / 1.53GB)...';
      _output = '';
    });
    try {
      await llm.downloadCompressedStrongModel(
        onProgress: (progress) {
          if (!mounted) return;
          setState(() {
            _status =
                'تنزيل النموذج المتوازن: ' +
                (progress * 100).toStringAsFixed(0) +
                '%';
          });
        },
      );
      if (mounted) {
        setState(() => _status = 'تم تجهيز النموذج المتوازن.');
      }
    } catch (error) {
      if (mounted) {
        setState(() =>
            _output = 'فشل تجهيز النموذج المتوازن: ' + error.toString());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _downloadCompact() async {
    final llm = ref.read(localLLMServiceProvider);
    setState(() {
      _busy = true;
      _status = 'جاري تنزيل النموذج الخفيف...';
      _output = '';
    });
    try {
      await llm.downloadCompactModel(
        onProgress: (progress) {
          if (!mounted) return;
          setState(() {
            _status =
                'تنزيل النموذج الخفيف: ' +
                (progress * 100).toStringAsFixed(0) +
                '%';
          });
        },
      );
      if (mounted) setState(() => _status = 'تم تجهيز النموذج الخفيف.');
    } catch (error) {
      if (mounted) setState(() => _output = 'فشل تجهيز النموذج الخفيف: ' + error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cleanupUnusedModels() async {
    final llm = ref.read(localLLMServiceProvider);
    if (_busy) return;

    setState(() {
      _busy = true;
      _status = 'جاري تنظيف النماذج غير المستخدمة...';
    });

    try {
      final freed = await llm.cleanupUnusedModels();
      if (!mounted) return;
      final mb = (freed / (1024 * 1024)).round();
      setState(() {
        _status = mb == 0
            ? 'لا توجد نماذج إضافية للحذف.'
            : 'تم تحرير نحو ' + mb.toString() + 'MB من التخزين.';
      });
    } catch (error) {
      if (mounted) {
        setState(() => _output = 'تعذر تنظيف النماذج: ' + error.toString());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickModel() async {
    final llm = ref.read(localLLMServiceProvider);
    setState(() {
      _busy = true;
      _status = 'جاري نسخ النموذج وفحصه...';
      _output = '';
    });

    try {
      await llm.pickModel(
        onProgress: (progress) {
          if (!mounted) return;
          setState(() {
            _status =
                'جاري تجهيز ملف GGUF: ' +
                (progress * 100).toStringAsFixed(0) +
                '%';
          });
        },
      );
      if (!mounted) return;
      setState(() => _status = 'تم تجهيز النموذج بنجاح.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _output = 'تعذر اختيار النموذج: ' + error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _askCurriculum() async {
    final question = _input.text.trim();
    if (question.isEmpty) return;
    if (!await _ensureModel()) return;

    setState(() {
      _busy = true;
      _status = 'جاري البحث في المنهاج ثم توليد الإجابة...';
      _output = '';
      _sources = const [];
    });

    try {
      final retrieval = CurriculumRetrievalService(ref.read(databaseProvider));
      final hits = await retrieval.search(
        question,
        subjectId: _subjectId,
        lessonId: _lessonId,
      );

      if (hits.isEmpty) {
        setState(() {
          _output =
              'لا توجد مقتطفات مطابقة في المنهاج المحلي. انتقل إلى «المعلّم الذكي» للبحث في المصادر الموثوقة على الويب عند توفر الخادم.';
        });
        return;
      }

      final context = retrieval.buildContext(hits);
      final answer = await ref
          .read(localAIEngineProvider)
          .answerFromCurriculum(
            question,
            context,
            onToken: (token) {
              if (mounted) setState(() {
            _output += token;
            _status = 'يكتب الآن...';
          });
            },
          );

      if (!mounted) return;
      setState(() {
        _output = answer;
        _sources = hits;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _output = 'تعذر الإجابة من المنهاج: ' + error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = '';
        });
      }
    }
  }

  Future<void> _run(
    Future<String> Function(
      String input, {
      void Function(String token)? onToken,
    }) action,
  ) async {
    final input = _input.text.trim();
    if (input.isEmpty) return;
    if (!await _ensureModel()) return;

    setState(() {
      _busy = true;
      _status = 'جاري التوليد محلياً...';
      _output = '';
      _sources = const [];
    });

    try {
      final result = await action(
        input,
        onToken: (token) {
          if (mounted) setState(() => _output += token);
        },
      );
      if (!mounted) return;
      setState(() => _output = result);
    } catch (error) {
      if (!mounted) return;
      setState(() => _output = 'تعذر تشغيل الذكاء الاصطناعي: ' + error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = '';
        });
      }
    }
  }

  Future<void> _stop() async {
    try {
      await ref.read(localAIEngineProvider).stop();
      if (mounted) {
        setState(() {
          _busy = false;
          _status = 'تم إيقاف التوليد.';
        });
      }
    } catch (error) {
      if (mounted) setState(() => _status = 'تعذر إيقاف التوليد: ' + error.toString());
    }
  }

  Future<void> _generateAndSaveQuestions() async {
    final input = _input.text.trim();
    if (input.isEmpty) return;
    if (!await _ensureModel()) return;

    setState(() {
      _busy = true;
      _status = 'جاري توليد بنك الأسئلة...';
      _output = '';
      _sources = const [];
    });

    try {
      final items = await ref
          .read(localAIEngineProvider)
          .generateQuestionsStructured(input);
      final actions = ref.read(databaseActionsProvider);
      var saved = 0;

      for (final item in items) {
        await actions.addQuestion(
          question: item['question'] as String,
          answer: item['answer'] as String,
          subjectId: _subjectId,
          explanation: item['explanation'] as String?,
          source: 'AI محلي • مولّد من المحتوى المدخل',
          lessonId: _lessonId,
          optionsJson: jsonEncode(item['options']),
          difficulty: item['difficulty'] as int,
        );
        saved++;
      }

      if (!mounted) return;
      setState(() {
        _output = saved == 0
            ? 'النموذج لم يجد مادة كافية لتوليد أسئلة موثوقة.'
            : 'تم حفظ ' + saved.toString() + ' أسئلة حقيقية في بنك الأسئلة.';
      });
    } catch (error) {
      if (mounted) setState(() => _output = 'لم يتم حفظ أي سؤال: ' + error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = '';
        });
      }
    }
  }

  Future<void> _generateAndSaveFlashcards() async {
    final input = _input.text.trim();
    if (input.isEmpty) return;
    if (!await _ensureModel()) return;

    setState(() {
      _busy = true;
      _status = 'جاري توليد بطاقات المراجعة...';
      _output = '';
      _sources = const [];
    });

    try {
      final items = await ref
          .read(localAIEngineProvider)
          .generateFlashcardsStructured(input);
      final actions = ref.read(databaseActionsProvider);
      var saved = 0;

      for (final item in items) {
        await actions.addFlashcard(
          front: item['front'] as String,
          back: item['back'] as String,
          subjectId: _subjectId,
          lessonId: _lessonId,
          tags: item['tags'] as String,
          difficulty: item['difficulty'] as int,
        );
        saved++;
      }

      if (!mounted) return;
      setState(() {
        _output = saved == 0
            ? 'النموذج لم يجد مادة كافية لتوليد بطاقات موثوقة.'
            : 'تم حفظ ' + saved.toString() + ' بطاقات مراجعة حقيقية.';
      });
    } catch (error) {
      if (mounted) setState(() => _output = 'لم يتم حفظ أي بطاقة: ' + error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final llm = ref.watch(localLLMServiceProvider);
    final engine = ref.watch(localAIEngineProvider);
    final subjects = ref.watch(subjects_ui.subjectsProvider).value ?? const <Subject>[];
    final lessons = ref.watch(lessonsProvider).value ?? const <Lesson>[];
    final filteredLessons = _subjectId == null
        ? const <Lesson>[]
        : lessons.where((l) => l.subjectId == _subjectId).toList();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('المختبر الذكي'),
        actions: [
          if (_busy)
            IconButton(
              onPressed: _stop,
              icon: const Icon(Icons.stop_circle_outlined),
              tooltip: 'إيقاف',
            ),
          IconButton(
            onPressed: _busy ? null : _pickModel,
            icon: const Icon(Icons.folder_open_rounded),
            tooltip: 'اختيار GGUF',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 23,
                        backgroundColor: scheme.primaryContainer,
                        child: Icon(Icons.auto_awesome, color: scheme.primary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'ذكاء محلي حقيقي',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: llm.isLoaded
                              ? scheme.primaryContainer
                              : scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Text(
                          llm.isLoaded ? 'جاهز' : 'غير جاهز',
                          style: TextStyle(
                            color: llm.isLoaded ? scheme.primary : null,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'يعمل على الهاتف نفسه. الخيار المتوازن يستخدم نموذج 4B مضغوطاً بحجم يقارب 1.53GB، والخيار الخفيف يقارب 1.12GB. بعد التحميل يصبح التوليد محلياً.',
                  ),
                  if (llm.isLoaded) ...[
                    const SizedBox(height: 12),
                    Text(
                      (llm.loadedModel?.name ?? 'نموذج GGUF مخصص') +
                          (llm.loadedModel == null
                              ? ''
                              : ' • ' + llm.loadedModel!.sizeLabel),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _cleanupUnusedModels,
                      icon: const Icon(Icons.cleaning_services_outlined),
                      label: const Text('تنظيف النماذج غير المستخدمة'),
                    ),
                  ],
                  if (!llm.isLoaded) ...[
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _busy ? null : _ensureModel,
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('تجهيز النموذج المجاني'),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: _busy ? null : _downloadBalanced,
                      icon: const Icon(Icons.auto_awesome_outlined),
                      label: const Text('تنزيل النموذج المتوازن 1.53GB'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _downloadCompact,
                      icon: const Icon(Icons.speed_rounded),
                      label: const Text('تنزيل النموذج الخفيف 1.12GB'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _restoreModel,
                      icon: const Icon(Icons.restore_rounded),
                      label: const Text('استعادة نموذج محفوظ'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 12),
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
          ],
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _subjectId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'المادة التي تريد التركيز عليها',
              prefixIcon: Icon(Icons.menu_book_outlined),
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
            onChanged: _busy
                ? null
                : (value) => setState(() {
                    _subjectId = value;
                    _lessonId = null;
                  }),
          ),
          if (_subjectId != null) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              initialValue: _lessonId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'الدرس',
                prefixIcon: Icon(Icons.auto_stories_outlined),
              ),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('كل دروس المادة'),
                ),
                ...filteredLessons.map(
                  (lesson) => DropdownMenuItem<int?>(
                    value: lesson.id,
                    child: Text(lesson.title),
                  ),
                ),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _lessonId = value),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _input,
            minLines: 5,
            maxLines: 12,
            textDirection: TextDirection.rtl,
            decoration: const InputDecoration(
              labelText: 'ماذا تريد من الذكاء؟',
              hintText:
                  'مثال: اشرح لي قانون نيوتن الثاني خطوة خطوة مع مثال بسيط.',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.edit_note_rounded),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _PromptChip(
                label: 'شرح',
                icon: Icons.school_outlined,
                onTap: () => _input.text =
                    'اشرح لي الفكرة خطوة خطوة وبأسلوب طالب بكالوريا.',
                enabled: !_busy,
              ),
              _PromptChip(
                label: 'تلخيص',
                icon: Icons.summarize_outlined,
                onTap: () => _input.text =
                    'لخص هذا المحتوى مع أهم النقاط والقوانين وما يجب حفظه.',
                enabled: !_busy,
              ),
              _PromptChip(
                label: 'اختبرني',
                icon: Icons.quiz_outlined,
                onTap: () => _input.text =
                    'اختبرني بهذا المحتوى بثلاثة أسئلة متدرجة، ثم صحح لي إجاباتي.',
                enabled: !_busy,
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _askCurriculum,
            icon: const Icon(Icons.menu_book_rounded),
            label: const Text('اسأل من المنهاج'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _busy ? null : () => _run(engine.summarize),
                  icon: const Icon(Icons.summarize_outlined),
                  label: const Text('تلخيص'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _busy ? null : _generateAndSaveQuestions,
                  icon: const Icon(Icons.quiz_outlined),
                  label: const Text('توليد أسئلة'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _generateAndSaveFlashcards,
                  icon: const Icon(Icons.style_outlined),
                  label: const Text('توليد بطاقات'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _run(engine.explainMistake),
                  icon: const Icon(Icons.error_outline),
                  label: const Text('شرح خطأ'),
                ),
              ),
            ],
          ),
          if (_busy) ...[
            const SizedBox(height: 18),
            const LinearProgressIndicator(),
          ],
          if (_output.isNotEmpty) ...[
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: SelectableText(
                  _output,
                  textDirection: TextDirection.rtl,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    height: 1.7,
                  ),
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
                    Text(
                      'مصادر الإجابة',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ..._sources.map(
                      (s) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: const Icon(Icons.description_outlined),
                        title: Text(s.title),
                        subtitle: Text(
                          'الصفحة ' +
                              s.pageNumber.toString() +
                              ' • تطابق ' +
                              s.score.toString(),
                        ),
                      ),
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

class _PromptChip extends StatelessWidget {
  const _PromptChip({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.enabled,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      onPressed: enabled ? onTap : null,
      avatar: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}
