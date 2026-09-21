abstract class AIEngine {
  Future<String> summarize(String input);
  Future<String> generateQuestions(String subject);
  Future<String> generateFlashcards(String subject);
  Future<String> explainMistake(String mistake);
  Future<String> adaptDifficulty(String performanceSummary);
  Future<String> answerFromCurriculum(String question, String context);
}

class AIPromptTemplates {
  const AIPromptTemplates();

  static String summarize(String input) =>
      'قم بتلخيص المحتوى التالي بطريقة مختصرة ومنظمة للطالب: $input';

  static String generateQuestions(String subject) =>
      'أنت معلم متخصص. أوجد 5 أسئلة تدريبية حول $subject مع إجابات قصيرة.';

  static String generateFlashcards(String subject) =>
      'أنشئ بطاقات مراجعة ذكية للموضوع $subject: تعريف، مثال، ملخص، سؤال.';

  static String explainMistake(String mistake) =>
      'اشرح الخطأ التالي بشكل تعليمي ومبسط، مع تحديد السبب الصحيح: $mistake';

  static String adaptDifficulty(String performanceSummary) =>
      'حلّل أداء الطالب من هذه المعلومات وحدّد مستوى الصعوبة المناسب: $performanceSummary';
}

class LocalAIEngine implements AIEngine {
  const LocalAIEngine();

  @override
  Future<String> summarize(String input) async {
    final prompt = AIPromptTemplates.summarize(input);
    return _respond('ملخص الدراسة', prompt, input);
  }

  @override
  Future<String> generateQuestions(String subject) async {
    final prompt = AIPromptTemplates.generateQuestions(subject);
    return _respond('أسئلة تدريبية', prompt, subject);
  }

  @override
  Future<String> generateFlashcards(String subject) async {
    final prompt = AIPromptTemplates.generateFlashcards(subject);
    return _respond('بطاقات مراجعة', prompt, subject);
  }

  @override
  Future<String> explainMistake(String mistake) async {
    final prompt = AIPromptTemplates.explainMistake(mistake);
    return _respond('شرح الخطأ', prompt, mistake);
  }

  @override
  Future<String> answerFromCurriculum(String question, String context) async {
    final trimmed = context.trim();
    if (trimmed.isEmpty) {
      return 'لا يوجد محتوى من المنهاج للإجابة عنه.';
    }
    return 'إجابة مبنية على المصادر المحلية للمنهاج:\n\n'
        '$trimmed\n\n'
        'السؤال: $question';
  }

  @override
  Future<String> adaptDifficulty(String performanceSummary) async {
    final prompt = AIPromptTemplates.adaptDifficulty(performanceSummary);
    return _respond('تكييف الصعوبة', prompt, performanceSummary);
  }

  String _respond(String label, String prompt, String context) {
    final normalized = context.trim();
    final summary = normalized.isEmpty ? 'محتوى غير محدد' : normalized;
    return '$label\n\n$prompt\n\nالناتج المبدئي: $summary\n- النقطة الأساسية: استخدم طريقة تحليل قصيرة وفعالة.\n- التوصية: راجع المفاهيم الأساسية قبل الانتقال إلى أسئلة أعلى مستوى.';
  }
}
