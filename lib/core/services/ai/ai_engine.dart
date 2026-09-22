import 'local_llm_service.dart';

abstract class AIEngine {
  Future<String> summarize(String input);
  Future<String> generateQuestions(String subject);
  Future<String> generateFlashcards(String subject);
  Future<String> explainMistake(String mistake);
  Future<String> adaptDifficulty(String performanceSummary);
  Future<String> answerFromCurriculum(String question, String context);
}

class AIPromptTemplates {
  static String summarize(String input) =>
      '''أنت مساعد دراسة للباكالوريا السورية.
لخّص النص العربي التالي بدقة، دون اختراع معلومات.
أخرج: الفكرة العامة، أهم النقاط، المصطلحات، وما يجب حفظه.
النص:
$input''';

  static String generateQuestions(String subject) =>
      '''أنت مدرس باكالوريا سورية.
أنشئ 5 أسئلة تدريبية عن الموضوع التالي، مع إجابة صحيحة وشرح مختصر.
لا تخترع معلومات خارج الموضوع.
الموضوع:
$subject''';

  static String generateFlashcards(String subject) =>
      '''أنشئ بطاقات مراجعة عربية دقيقة من المحتوى التالي.
كل بطاقة: سؤال | جواب.
ركز على التعاريف والقوانين والحقائق المهمة.
المحتوى:
$subject''';

  static String explainMistake(String mistake) =>
      '''اشرح الخطأ التالي لطالب باكالوريا سورية بطريقة تعليمية.
حدد سبب الخطأ، التصحيح، وكيف يتجنب تكراره.
الخطأ:
$mistake''';

  static String adaptDifficulty(String performanceSummary) =>
      '''حلّل أداء الطالب التالي وحدد مستوى الأسئلة المناسب: سهل أو متوسط أو صعب، مع سبب مختصر.
$performanceSummary''';

  static String curriculumAnswer(String question, String context) =>
      '''أجب عن السؤال اعتماداً فقط على مقتطفات المنهاج المرفقة.
إذا لم تكفِ المعلومات، قل بوضوح إن المعلومات غير كافية.
لا تخترع إجابة.
السؤال:
$question

مقتطفات المنهاج:
$context

أعط جواباً تعليمياً واضحاً، ثم اذكر المصادر بين قوسين بصيغة رقم الوثيقة ورقم الصفحة.''';
}

class LocalAIEngine implements AIEngine {
  LocalAIEngine([LocalLLMService? service])
    : llm = service ?? LocalLLMService();

  final LocalLLMService llm;

  Future<String> _run(String prompt) => llm.generate(prompt: prompt);

  @override
  Future<String> summarize(String input) =>
      _run(AIPromptTemplates.summarize(input));

  @override
  Future<String> generateQuestions(String subject) =>
      _run(AIPromptTemplates.generateQuestions(subject));

  @override
  Future<String> generateFlashcards(String subject) =>
      _run(AIPromptTemplates.generateFlashcards(subject));

  @override
  Future<String> explainMistake(String mistake) =>
      _run(AIPromptTemplates.explainMistake(mistake));

  @override
  Future<String> answerFromCurriculum(String question, String context) =>
      _run(AIPromptTemplates.curriculumAnswer(question, context));

  @override
  Future<String> adaptDifficulty(String performanceSummary) =>
      _run(AIPromptTemplates.adaptDifficulty(performanceSummary));
}
