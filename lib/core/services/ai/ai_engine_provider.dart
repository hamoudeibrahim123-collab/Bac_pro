import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ai_engine.dart';

final localAIEngineProvider = Provider<AIEngine>((ref) {
  return LocalAIEngine();
});
