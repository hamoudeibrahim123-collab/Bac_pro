import 'dart:convert';

import 'local_llm_service.dart';

abstract class AIEngine {
  Future<String> summarize(String input);
  Future<String> generateQuestions(String subject);
  Future<String> generateFlashcards(String subject);
  Future<String> explainMistake(String mistake);
  Future<String> adaptDifficulty(String performanceSummary);
  Future<String> answerFromCurriculum(String question, String context);
  Future<List<Map<String, dynamic>>> generateQuestionsStructured(String content);
  Future<List<Map<String, dynamic>>> generateFlashcardsStructured(String content);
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

  static String structuredQuestions(String content) =>
      '''أنت مولّد أسئلة للباكالوريا السورية.
اعتمد حصراً على المحتوى المعطى. لا تضف معلومة غير موجودة فيه.
أخرج JSON صالحاً فقط، بلا Markdown ولا شرح خارج JSON.
الصيغة مصفوفة من 5 عناصر، كل عنصر يحوي question وanswer وexplanation وoptions وdifficulty.
difficulty رقم من 1 إلى 3، وoptions مصفوفة فارغة إذا لم يكن السؤال اختيارياً.
إذا كان المحتوى غير كافٍ لا تخمّن.
المحتوى:
$content''';

  static String structuredFlashcards(String content) =>
      '''أنت مولّد بطاقات مراجعة للباكالوريا السورية.
اعتمد حصراً على المحتوى المعطى. لا تضف معلومة غير موجودة فيه.
أخرج JSON صالحاً فقط، بلا Markdown ولا شرح خارج JSON.
الصيغة مصفوفة من 5 عناصر، كل عنصر يحوي front وback وtags وdifficulty.
difficulty رقم من 1 إلى 3. لا تخمّن إذا كانت المعلومة غير موجودة.
المحتوى:
$content''';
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
  Future<List<Map<String, dynamic>>> generateQuestionsStructured(String content) async {
    final raw = await _run(AIPromptTemplates.structuredQuestions(content));
    return AIJsonParser.parseQuestions(raw);
  }

  @override
  Future<List<Map<String, dynamic>>> generateFlashcardsStructured(String content) async {
    final raw = await _run(AIPromptTemplates.structuredFlashcards(content));
    return AIJsonParser.parseFlashcards(raw);
  }

  @override
  Future<String> adaptDifficulty(String performanceSummary) =>
      _run(AIPromptTemplates.adaptDifficulty(performanceSummary));
}

class AIJsonParser {
  static dynamic _decode(String raw) {
    var value = raw.trim();
    if (value.startsWith('```')) {
      value = value.replaceFirst(RegExp(r'^```(?:json)?\\s*'), '');
      value = value.replaceFirst(RegExp(r'\s*```, '');
    }
    final start = value.indexOf('[');
    final end = value.lastIndexOf(']');
    if (start < 0 || end <= start) throw const FormatException('النموذج لم يُرجع JSON صالحاً.');
    return jsonDecode(value.substring(start, end + 1));
  }

  static List<Map<String, dynamic>> parseQuestions(String raw) {
    final decoded = _decode(raw);
    if (decoded is! List) throw const FormatException('صيغة الأسئلة غير صحيحة.');
    final result = <Map<String, dynamic>>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final q = item['question']?.toString().trim() ?? '';
      final a = item['answer']?.toString().trim() ?? '';
      if (q.isEmpty || a.isEmpty) continue;
      final options = item['options'] is List ? (item['options'] as List).map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList() : <String>[];
      result.add({'question': q, 'answer': a, 'explanation': item['explanation']?.toString().trim(), 'options': options, 'difficulty': _difficulty(item['difficulty'])});
    }
    if (result.isEmpty) throw const FormatException('لم يتم العثور على أسئلة صالحة للحفظ.');
    return result;
  }

  static List<Map<String, dynamic>> parseFlashcards(String raw) {
    final decoded = _decode(raw);
    if (decoded is! List) throw const FormatException('صيغة البطاقات غير صحيحة.');
    final result = <Map<String, dynamic>>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final front = item['front']?.toString().trim() ?? '';
      final back = item['back']?.toString().trim() ?? '';
      if (front.isEmpty || back.isEmpty) continue;
      result.add({'front': front, 'back': back, 'tags': item['tags']?.toString().trim() ?? '', 'difficulty': _difficulty(item['difficulty'])});
    }
    if (result.isEmpty) throw const FormatException('لم يتم العثور على بطاقات صالحة للحفظ.');
    return result;
  }

  static int _difficulty(dynamic value) {
    final n = int.tryParse(value?.toString() ?? '') ?? 2;
    return n.clamp(1, 3);
  }
}), '');
    }
    final start = value.indexOf('[');
    final end = value.lastIndexOf(']');
    if (start < 0 || end <= start) throw const FormatException('النموذج لم يُرجع JSON صالحاً.');
    return jsonDecode(value.substring(start, end + 1));
  }

  static List<Map<String, dynamic>> parseQuestions(String raw) {
    final decoded = _decode(raw);
    if (decoded is! List) throw const FormatException('صيغة الأسئلة غير صحيحة.');
    final result = <Map<String, dynamic>>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final q = item['question']?.toString().trim() ?? '';
      final a = item['answer']?.toString().trim() ?? '';
      if (q.isEmpty || a.isEmpty) continue;
      final options = item['options'] is List ? (item['options'] as List).map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList() : <String>[];
      result.add({'question': q, 'answer': a, 'explanation': item['explanation']?.toString().trim(), 'options': options, 'difficulty': _difficulty(item['difficulty'])});
    }
    if (result.isEmpty) throw const FormatException('لم يتم العثور على أسئلة صالحة للحفظ.');
    return result;
  }

  static List<Map<String, dynamic>> parseFlashcards(String raw) {
    final decoded = _decode(raw);
    if (decoded is! List) throw const FormatException('صيغة البطاقات غير صحيحة.');
    final result = <Map<String, dynamic>>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final front = item['front']?.toString().trim() ?? '';
      final back = item['back']?.toString().trim() ?? '';
      if (front.isEmpty || back.isEmpty) continue;
      result.add({'front': front, 'back': back, 'tags': item['tags']?.toString().trim() ?? '', 'difficulty': _difficulty(item['difficulty'])});
    }
    if (result.isEmpty) throw const FormatException('لم يتم العثور على بطاقات صالحة للحفظ.');
    return result;
  }

  static int _difficulty(dynamic value) {
    final n = int.tryParse(value?.toString() ?? '') ?? 2;
    return n.clamp(1, 3);
  }
}