import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ai_engine.dart';
import 'local_llm_service.dart';

final localLLMServiceProvider = Provider<LocalLLMService>((ref) {
  final service = LocalLLMService();
  ref.onDispose(service.dispose);
  return service;
});

final localAIEngineProvider = Provider<AIEngine>((ref) {
  return LocalAIEngine(ref.watch(localLLMServiceProvider));
});
