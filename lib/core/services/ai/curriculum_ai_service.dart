import '../../../features/curriculum/curriculum_retrieval.dart';
import 'ai_engine.dart';

class CurriculumAIService {
  CurriculumAIService({required this.engine, required this.retrieval});
  final AIEngine engine;
  final CurriculumRetrievalService retrieval;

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

    if (results.isEmpty) {
      return 'لم أجد محتوى مطابقاً في المصادر المضافة. '
          'أضف ملف المنهاج أو جرّب سؤالاً مرتبطاً بمحتوى موجود.';
    }

    final context = results
        .map(
          (result) =>
              '[${result.chunk.documentId}، صفحة ${result.chunk.pageNumber}] '
              '${result.chunk.content}',
        )
        .join('\n\n');

    return engine.answerFromCurriculum(question, context);
  }
}
