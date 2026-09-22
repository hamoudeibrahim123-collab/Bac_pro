import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/ai/ai_engine_provider.dart';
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
  Future<void> ask() async {
    final text = q.text.trim();
    if (text.isEmpty) return;
    setState(() => loading = true);
    try {
      final retrieval = CurriculumRetrievalService(ref.read(databaseProvider));
      final found = await retrieval.search(text);
      if (found.isEmpty) {\n        if (mounted) {\n          setState(() {\n            answer = 'لم أجد مقتطفاً مطابقاً من المنهاج المستورد. استورد مصدر المنهاج أولاً حتى لا يعطي المعلم إجابة غير موثقة.';\n            hits = const [];\n          });\n        }\n        return;\n      }\n      final context = retrieval.buildContext(found);
      final result = await ref.read(localAIEngineProvider).answerFromCurriculum(text, context);
      if (mounted) setState(() { answer = result; hits = found; });
    } catch (e) {
      if (mounted) setState(() => answer = 'تعذر تشغيل المعلم الذكي: ' + e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }
  @override void dispose() { q.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('المعلم الذكي المحلي')), body: ListView(padding: const EdgeInsets.all(16), children: [
    const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('يعتمد على نموذج GGUF المحلي، ويسترجع مصادر المنهاج المستوردة قبل الإجابة. إذا لم يكن النموذج محملاً سيظهر الخطأ الحقيقي بدلاً من إجابة وهمية.'))),
    TextField(controller: q, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'اكتب ما لم تفهمه')),
    const SizedBox(height: 10),
    FilledButton.icon(onPressed: loading ? null : ask, icon: const Icon(Icons.school), label: Text(loading ? 'جاري التفكير…' : 'اسأل المعلم')),
    if (answer.isNotEmpty) Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(answer))),
    if (hits.isNotEmpty) Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const Text('مصادر المنهاج المستخدمة', style: TextStyle(fontWeight: FontWeight.bold)), ...hits.map((h) => Text(h.title + ' • صفحة ' + h.pageNumber.toString()))]))),
  ]));
}
