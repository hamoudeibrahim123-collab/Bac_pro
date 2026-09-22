import '../../../features/curriculum/curriculum_retrieval.dart';
import 'ai_engine.dart';
import 'web_search_service.dart';

class CurriculumAIService {
  CurriculumAIService({
    required this.engine,
    required this.retrieval,
    WebSearchService? webSearch,
  }) : webSearch = webSearch ?? WebSearchService();

  final AIEngine engine;
  final CurriculumRetrievalService retrieval;
  final WebSearchService webSearch;

  Future<String> answerFromCurriculum(
    String question, {
    int? subjectId,
    int? lessonId,
  }) async {
    final results = await retrieval.search(
      question,
      subjectId: subjectId,
      lessonId: lessonId,
    );

    if (results.isNotEmpty) {
      final context = results
          .map(
            (result) =>
                '[${result.chunk.documentId}، صفحة ${result.chunk.pageNumber}] '
                '${result.chunk.content}',
          )
          .join('\n\n');
      return engine.answerFromCurriculum(question, context);
    }

    WebSearchResponse web;
    try {
      web = await webSearch.search(question);
    } catch (_) {
      return 'لم أجد الإجابة في ملفات المنهاج، والبحث الويب غير متاح حالياً. '
          'يمكنك الاستمرار باستخدام المنهاج المحلي دون إنترنت. لن أخمّن الإجابة.';
    }
    if (web.results.isEmpty) {
      if (!web.configured) {
        return 'لم أجد الإجابة في ملفات المنهاج، والبحث الويب الموثوق غير مهيأ. '
            'يمكنك الاستمرار باستخدام التطبيق محلياً دون إنترنت. لن أخمّن الإجابة.';
      }
      return 'لم أجد مصدراً موثوقاً كافياً على الويب للإجابة. لن أخمّن الإجابة.';
    }

    final context = web.results
        .map(
          (source) =>
              '[مصدر موثوق: ${source.title} | ${source.url}] '
              '${source.snippet}',
        )
        .join('\n\n');
    return engine.answerFromCurriculum(
      question,
      'هذه مقتطفات من نتائج ويب موثوقة ومفلترة حسب قائمة المصادر المسموح بها. '
      'اعتمد عليها فقط، ولا تخترع معلومات. إذا لم تكفِ، قل إن المعلومات غير كافية.\n\n'
      '$context',
    );
  }

  void dispose() => webSearch.dispose();
}
