import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/auth_repository.dart';
import 'ai_engine.dart';
import 'hybrid_ai_engine.dart';
import 'local_llm_service.dart';
import 'remote_ai_service.dart';

final localLLMServiceProvider = Provider<LocalLLMService>((ref) {
  final service = LocalLLMService();
  ref.onDispose(service.dispose);
  return service;
});

final localAIEngineProvider = Provider<AIEngine>((ref) {
  return LocalAIEngine(ref.watch(localLLMServiceProvider));
});

final remoteAIServiceProvider = Provider<RemoteAIService>((ref) {
  final service = RemoteAIService(ref.watch(authRepositoryProvider));
  ref.onDispose(service.dispose);
  return service;
});

final aiEngineProvider = Provider<AIEngine>((ref) {
  return HybridAIEngine(
    local: ref.watch(localLLMServiceProvider),
    remote: ref.watch(remoteAIServiceProvider),
  );
});
