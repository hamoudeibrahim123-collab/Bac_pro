import 'ai_engine.dart';
import 'local_llm_service.dart';
import 'remote_ai_service.dart';

class HybridAIEngine implements AIEngine {
  HybridAIEngine({required this.local, required this.remote});

  final LocalLLMService local;
  final RemoteAIService remote;

  Future<AIEngine> _engine() async {
    if (!local.isLoaded) {
      try {
        await local.loadAnyStoredModel();
      } catch (_) {
        // A missing or corrupt local model must not prevent cloud AI.
      }
    }
    return local.isLoaded ? LocalAIEngine(local) : _RemoteAIEngineAdapter(remote);
  }

  Future<String> _run(Future<String> Function(AIEngine engine) action) async {
    return action(await _engine());
  }

  @override
  Future<String> summarize(String input, {void Function(String token)? onToken}) =>
      _run((engine) => engine.summarize(input, onToken: onToken));

  @override
  Future<String> generateQuestions(String subject, {void Function(String token)? onToken}) =>
      _run((engine) => engine.generateQuestions(subject, onToken: onToken));

  @override
  Future<String> generateFlashcards(String subject, {void Function(String token)? onToken}) =>
      _run((engine) => engine.generateFlashcards(subject, onToken: onToken));

  @override
  Future<String> explainMistake(String mistake, {void Function(String token)? onToken}) =>
      _run((engine) => engine.explainMistake(mistake, onToken: onToken));

  @override
  Future<String> adaptDifficulty(String performanceSummary, {void Function(String token)? onToken}) =>
      _run((engine) => engine.adaptDifficulty(performanceSummary, onToken: onToken));

  @override
  Future<String> answerFromCurriculum(String question, String context, {void Function(String token)? onToken}) =>
      _run((engine) => engine.answerFromCurriculum(question, context, onToken: onToken));

  @override
  Future<List<Map<String, dynamic>>> generateQuestionsStructured(String content) =>
      _run((engine) => engine.generateQuestionsStructured(content));

  @override
  Future<List<Map<String, dynamic>>> generateFlashcardsStructured(String content) =>
      _run((engine) => engine.generateFlashcardsStructured(content));

  @override
  Future<void> stop() async {
    await local.stop().catchError((_) {});
    await remote.stop();
  }
}

class _RemoteAIEngineAdapter implements AIEngine {
  _RemoteAIEngineAdapter(this.remote);
  final RemoteAIService remote;

  Future<String> _chat(String user, {
    String system = AIPromptTemplates.system,
    int maxTokens = 700,
    double temperature = 0.2,
    void Function(String token)? onToken,
  }) => remote.generateChat(
        system: system,
        user: user + '\n\n/no_think',
        maxTokens: maxTokens,
        temperature: temperature,
        onToken: onToken,
      );

  @override
  Future<String> summarize(String input, {void Function(String token)? onToken}) =>
      _chat(AIPromptTemplates.summarize(input), system: AIPromptTemplates.reviewSystem, onToken: onToken);

  @override
  Future<String> generateQuestions(String subject, {void Function(String token)? onToken}) =>
      _chat(AIPromptTemplates.generateQuestions(subject), system: AIPromptTemplates.examSystem, maxTokens: 900, onToken: onToken);

  @override
  Future<String> generateFlashcards(String subject, {void Function(String token)? onToken}) =>
      _chat(AIPromptTemplates.generateFlashcards(subject), system: AIPromptTemplates.reviewSystem, maxTokens: 900, onToken: onToken);

  @override
  Future<String> explainMistake(String mistake, {void Function(String token)? onToken}) =>
      _chat(AIPromptTemplates.explainMistake(mistake), system: AIPromptTemplates.tutorSystem, onToken: onToken);

  @override
  Future<String> adaptDifficulty(String performanceSummary, {void Function(String token)? onToken}) =>
      _chat(AIPromptTemplates.adaptDifficulty(performanceSummary), system: AIPromptTemplates.reviewSystem, onToken: onToken);

  @override
  Future<String> answerFromCurriculum(String question, String context, {void Function(String token)? onToken}) =>
      _chat(AIPromptTemplates.curriculumAnswer(question, context), system: AIPromptTemplates.tutorSystem, maxTokens: 900, temperature: 0.12, onToken: onToken);

  @override
  Future<List<Map<String, dynamic>>> generateQuestionsStructured(String content) async {
    final raw = await _chat(AIPromptTemplates.structuredQuestions(content), system: AIPromptTemplates.examSystem, maxTokens: 1100, temperature: 0.05);
    try {
      return AIJsonParser.parseQuestions(raw);
    } on FormatException {
      final repaired = await _chat(
        'أصلح JSON فقط دون تغيير المحتوى. أعد مصفوفة JSON صالحة فقط.\n' + raw,
        system: AIPromptTemplates.examSystem,
        maxTokens: 1200,
        temperature: 0.0,
      );
      return AIJsonParser.parseQuestions(repaired);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> generateFlashcardsStructured(String content) async {
    final raw = await _chat(AIPromptTemplates.structuredFlashcards(content), system: AIPromptTemplates.reviewSystem, maxTokens: 900, temperature: 0.05);
    try {
      return AIJsonParser.parseFlashcards(raw);
    } on FormatException {
      final repaired = await _chat(
        'أصلح JSON فقط دون تغيير المحتوى. أعد مصفوفة JSON صالحة فقط.\n' + raw,
        system: AIPromptTemplates.reviewSystem,
        maxTokens: 1000,
        temperature: 0.0,
      );
      return AIJsonParser.parseFlashcards(repaired);
    }
  }

  @override
  Future<void> stop() => remote.stop();
}