import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/ai/ai_engine_provider.dart';
import '../../core/services/ai/web_search_service.dart';
import '../../features/curriculum/curriculum_retrieval_service.dart';
import '../../database/database_provider.dart';

class SmartTutorScreen extends ConsumerStatefulWidget {
  const SmartTutorScreen({super.key});
  @override ConsumerState<SmartTutorScreen> createState() => _SmartTutorScreenState();
}
class _SmartTutorScreenState extends ConsumerState<SmartTutorScreen> {
  final q = TextEditingController();
  String answer = '';
  bool loading = false;
  List<CurriculumHit> hits = [];
  List<WebSearchResult> webSources = [];
  final webSearch = WebSearchService();
  Future<void> ask() async {
    final text = q.text.trim();
    if (text.isEmpty) return;
    setState(() => loading = true);
    try {
      final retrieval = CurriculumRetrievalService(ref.read(databaseProvider));
      final found = await retrieval.search(text);
      if (found.isNotEmpty) {
        final context = retrieval.buildContext(found);
        final result = await ref.read(localAIEngineProvider).answerFromCurriculum(text, context);
        if (mounted) {
          setState(() {
            answer = result;
            hits = found;
            webSources = const [];
          });
        }
        return;
      }

      WebSearchResponse web;
      try {
        web = await webSearch.search(text);
      } catch (_) {
        if (mounted) {
          setState(() {
            answer = 'لم أجد الإجابة في ملفات المنهاج، والبحث الويب غير متاح حالياً. يمكنك الاستمرار باستخدام المنهاج المحلي دون إنترنت.';
            hits = const [];
            webSources = const [];
          });
        }
        return;
      }
      if (web.results.isEmpty) {
        if (mounted) {
          setState(() {
            answer = web.configured
                ? 'لم أجد مصدراً موثوقاً مطابقاً للسؤال على الويب، لذلك لن أخمّن الإجابة.'
                : 'لم أجد الإجابة في ملفات المنهاج، والبحث الويب الموثوق غير مهيأ على الخادم. لن أخمّن الإجابة.';
            hits = const [];
            webSources = const [];
          });
        }
        return;
      }

      final webContext = web.results
          .map((source) => '[مصدر: ${source.title} | ${source.url}] ${source.snippet}')
          .join('\n\n');
      final result = await ref.read(localAIEngineProvider).answerFromCurriculum(
        text,
        'المعلومات التالية من نتائج ويب موثوقة ومفلترة حسب قائمة المصادر المسموح بها. '
        'استخدمها فقط، ولا تضف حقائق غير موجودة فيها. إذا كانت غير كافية فقل إن المعلومات غير كافية.\n\n$webContext',
      );
      if (mounted) {
        setState(() {
          answer = result;
          hits = const [];
          webSources = web.results;
        });
      }
    } catch (e) {
      if (mounted) setState(() => answer = 'تعذر تشغيل المعلم الذكي: ' + e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }
  @override void dispose() { q.dispose(); webSearch.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('المعلم الذكي المحلي')), body: ListView(padding: const EdgeInsets.all(16), children: [
    const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('يعتمد على نموذج GGUF المحلي، ويسترجع مصادر المنهاج المستوردة قبل الإجابة. إذا لم يكن النموذج محملاً سيظهر الخطأ الحقيقي بدلاً من إجابة وهمية.'))),
    TextField(controller: q, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'اكتب ما لم تفهمه')),
    const SizedBox(height: 10),
    FilledButton.icon(onPressed: loading ? null : ask, icon: const Icon(Icons.school), label: Text(loading ? 'جاري التفكير…' : 'اسأل المعلم')),
    if (answer.isNotEmpty) Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(answer))),
    if (hits.isNotEmpty) Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const Text('مصادر المنهاج المستخدمة', style: TextStyle(fontWeight: FontWeight.bold)), ...hits.map((h) => Text(h.title + ' • صفحة ' + h.pageNumber.toString()))]))),
    if (webSources.isNotEmpty) Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('مصادر الويب الموثوقة المستخدمة', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      ...webSources.map((s) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text('${s.title}\n${s.source}\n${s.url}', textDirection: TextDirection.ltr),
      )),
    ]))),
  ]));
}
