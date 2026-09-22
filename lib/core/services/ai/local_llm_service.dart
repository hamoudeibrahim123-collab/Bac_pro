import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:llama_flutter_android/llama_flutter_android.dart';
import 'package:path_provider/path_provider.dart';

class LocalLLMService {
  LocalLLMService();

  final LlamaController _controller = LlamaController();
  bool _loaded = false;
  String? _modelPath;

  bool get isLoaded => _loaded;
  String? get modelPath => _modelPath;

  Future<bool> hasStoredModel() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('\${directory.path}/ai_model.gguf').exists();
  }

  Future<bool> loadStoredModel() async {
    final directory = await getApplicationDocumentsDirectory();
    final path = '\${directory.path}/ai_model.gguf';
    if (!await File(path).exists()) return false;
    await loadModel(path);
    return true;
  }

  Future<String?> pickModel() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['gguf'],
    );
    if (result.isEmpty) return null;

    final source = File(result.files.single.path!);
    final directory = await getApplicationDocumentsDirectory();
    final target = File('${directory.path}/ai_model.gguf');
    if (source.path != target.path) {
      await source.copy(target.path);
    }

    await loadModel(target.path);
    return target.path;
  }

  Future<void> loadModel(String path) async {
    if (!await File(path).exists()) {
      throw StateError('ملف نموذج الذكاء الاصطناعي غير موجود.');
    }
    if (_loaded) {
      await _controller.dispose();
      _loaded = false;
    }

    final gpu = await _controller.detectGpu();
    await _controller.loadModel(
      modelPath: path,
      threads: 4,
      contextSize: 4096,
      gpuLayers: gpu.recommendedGpuLayers,
    );
    _modelPath = path;
    _loaded = true;
  }

  Future<String> generate({
    required String prompt,
    int maxTokens = 700,
    double temperature = 0.2,
  }) async {
    if (!_loaded) {
      throw StateError(
        'حمّل نموذج GGUF محلي أولاً من إعدادات الذكاء الاصطناعي.',
      );
    }

    final buffer = StringBuffer();
    final completer = Completer<void>();
    StreamSubscription<String>? subscription;

    subscription = _controller
        .generate(
          prompt: prompt,
          maxTokens: maxTokens,
          temperature: temperature,
          topP: 0.9,
          topK: 40,
          minP: 0.05,
          repeatPenalty: 1.1,
        )
        .listen(
          buffer.write,
          onError: (Object error, StackTrace stack) {
            if (!completer.isCompleted) completer.completeError(error, stack);
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
        );

    try {
      await completer.future;
      return buffer.toString().trim();
    } finally {
      await subscription.cancel();
    }
  }

  Future<void> dispose() async {
    if (_loaded) {
      await _controller.dispose();
      _loaded = false;
    }
  }
}
