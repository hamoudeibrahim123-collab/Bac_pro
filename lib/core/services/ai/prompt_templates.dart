class AIPromptTemplates {
  const AIPromptTemplates._();

  static String summarize(String content) =>
      '''
أنت مساعد دراسة محلي باللغة العربية.
لخّص المحتوى إلى نقاط قصيرة وواضحة، مع الحفاظ على التعاريف والقوانين والأفكار المهمة.

المحتوى:
$content
''';

  static String generateQuestions(String content, {int count = 5}) =>
      '''
أنشئ $count أسئلة تدريبية باللغة العربية من المحتوى التالي.
اجعل الأسئلة متنوعة ولا تضف معلومات غير موجودة في المحتوى.

المحتوى:
$content
''';

  static String generateFlashcards(String content, {int count = 5}) =>
      '''
أنشئ $count بطاقات مراجعة باللغة العربية من المحتوى التالي.
كل بطاقة يجب أن تختبر معلومة أو مفهومًا واحدًا.

المحتوى:
$content
''';

  static String explainMistake(String mistake, String context) =>
      '''
اشرح الخطأ التالي باللغة العربية بشكل تعليمي.
حدّد سبب الخطأ ثم اقترح طريقة تمنع تكراره.

الخطأ:
$mistake

السياق:
$context
''';
}
