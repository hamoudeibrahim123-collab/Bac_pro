import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ai_engine.dart';
import 'local_llm_service.dart';

final localLLMServiceProvider = Provider<LocalLLMService>((ref) {
  final service = LocalLLMService();
  ref.onDispose(() {
    unawaited(
      service.dispose().catchError((error, stackTrace) {
        developer.log(
          'Local LLM service disposal failed',
          name: 'bac_pro.ai',
          error: error,
          stackTrace: stackTrace,
        );
      }),
    );
  });
  return service;
});

final localAIEngineProvider = Provider<AIEngine>((ref) {
  return LocalAIEngine(ref.watch(localLLMServiceProvider));
});
