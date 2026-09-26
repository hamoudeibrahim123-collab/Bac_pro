import 'dart:async';
import 'dart:io';

import 'package:convert/convert.dart';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:llama_flutter_android/llama_flutter_android.dart';
import 'package:path_provider/path_provider.dart';

class LocalAIModelSpec {
  const LocalAIModelSpec({
    required this.id,
    required this.name,
    required this.fileName,
    required this.url,
    required this.sha256,
    required this.sizeLabel,
    required this.description,
  });

  final String id;
  final String name;
  final String fileName;
  final String url;
  final String sha256;
  final String sizeLabel;
  final String description;
}

class LocalLLMService {
  LocalLLMService({http.Client? client})
      : _client = client ?? http.Client();

  static const strongModel = LocalAIModelSpec(
    id: 'qwen3-4b-q4_k_m',
    name: 'Qwen3 4B • Q4_K_M',
    fileName: 'Qwen3-4B-Q4_K_M.gguf',
    url:
        'https://huggingface.co/Qwen/Qwen3-4B-GGUF/resolve/main/Qwen3-4B-Q4_K_M.gguf?download=true',
    sha256:
        '7485fe6f11af29433bc51cab58009521f205840f5b4ae3a32fa7f92e8534fdf5',
    sizeLabel: '2.5 GB',
    description: 'الخيار الأقوى للتفسير والاستدلال، ويحتاج مساحة وذاكرة أكبر.',
  );

  // Experimental low-storage build: keeps the 4B model family while reducing the GGUF file to ~1.53 GB.
  // Keep this opt-in until the curriculum benchmark confirms acceptable quality.
  static const compressedStrongModel = LocalAIModelSpec(
    id: 'qwen3-4b-iq2_m',
    name: 'Qwen3 4B • IQ2_M (Experimental)',
    fileName: 'Qwen3-4B-128K-UD-IQ2_M.gguf',
    url:
        'https://huggingface.co/unsloth/Qwen3-4B-128K-GGUF/resolve/main/Qwen3-4B-128K-UD-IQ2_M.gguf?download=true',
    sha256:
        '120d2f0f11d5fa5b95984cf627515aac576fa34025beea2e55d18273fcfd4204',
    sizeLabel: '1.53 GB',
    description: 'نسخة مضغوطة تجريبية من Qwen3 4B لتقليل التخزين؛ لا تعتمد كخيار افتراضي قبل اختبار الجودة.',
  );

  static const compactModel = LocalAIModelSpec(
    id: 'qwen2.5-1.5b-q4_k_m',
    name: 'Qwen2.5 1.5B • Q4_K_M',
    fileName: 'qwen2.5-1.5b-instruct-q4_k_m.gguf',
    url:
        'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf?download=true',
    sha256:
        '6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e',
    sizeLabel: '1.12 GB',
    description: 'الخيار الأخف للأجهزة محدودة الذاكرة.',
  );

  static const models = <LocalAIModelSpec>[
    compressedStrongModel,
    compactModel,
    strongModel,
  ];

  LlamaController _controller = LlamaController();
  final http.Client _client;
  bool _disposed = false;

  bool _loaded = false;
  bool _downloading = false;
  double _downloadProgress = 0;
  String? _modelPath;
  LocalAIModelSpec? _model;

  bool get isLoaded => _loaded;
  bool get isDownloading => _downloading;
  double get downloadProgress => _downloadProgress;
  String? get modelPath => _modelPath;
  LocalAIModelSpec? get loadedModel => _model;

  Future<String> _storedPath(LocalAIModelSpec model) async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path + '/' + model.fileName;
  }

  Future<bool> hasStoredModel([
    LocalAIModelSpec model = strongModel,
  ]) async {
    final file = File(await _storedPath(model));
    return await file.exists() && await file.length() > 100 * 1024 * 1024;
  }

  Future<bool> loadStoredModel([
    LocalAIModelSpec model = strongModel,
  ]) async {
    final path = await _storedPath(model);
    if (!await hasStoredModel(model)) return false;
    await loadModel(path, model: model);
    return true;
  }

  Future<bool> loadAnyStoredModel() async {
    if (await hasStoredModel(compressedStrongModel)) {
      await loadStoredModel(compressedStrongModel);
      return true;
    }
    if (await hasStoredModel(compactModel)) {
      await loadStoredModel(compactModel);
      return true;
    }
    if (await hasStoredModel(strongModel)) {
      await loadStoredModel(strongModel);
      return true;
    }
    final directory = await getApplicationDocumentsDirectory();
    final custom = File(directory.path + '/custom-model.gguf');
    if (await custom.exists() && await custom.length() > 100 * 1024 * 1024) {
      await loadModel(custom.path);
      return true;
    }
    return false;
  }


  Future<int> cleanupUnusedModels() async {
    final directory = await getApplicationDocumentsDirectory();
    final protectedPath = _modelPath;
    var freedBytes = 0;

    for (final model in models) {
      final file = File(directory.path + '/' + model.fileName);
      if (file.path == protectedPath) continue;
      if (!await file.exists()) continue;
      freedBytes += await file.length();
      await file.delete();
    }

    final custom = File(directory.path + '/custom-model.gguf');
    if (custom.path != protectedPath && await custom.exists()) {
      freedBytes += await custom.length();
      await custom.delete();
    }

    return freedBytes;
  }

  Future<String> pickModel({void Function(double progress)? onProgress}) async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['gguf'],
    );
    if (picked == null) {
      throw StateError('لم يتم اختيار ملف نموذج.');
    }

    final sourcePath = picked.path;
    if (sourcePath == null) {
      throw StateError('تعذر الوصول إلى مسار ملف النموذج على الجهاز.');
    }

    final targetDirectory = await getApplicationDocumentsDirectory();
    final target = File(targetDirectory.path + '/custom-model.gguf');
    final source = File(sourcePath);
    final total = await source.length();
    var copied = 0;
    final sink = target.openWrite();

    try {
      await for (final chunk in source.openRead()) {
        sink.add(chunk);
        copied += chunk.length;
        onProgress?.call(total == 0 ? 0 : copied / total);
      }
    } finally {
      await sink.close();
    }

    await loadModel(target.path);
    return target.path;
  }

  Future<String> downloadDefaultModel({
    void Function(double progress)? onProgress,
  }) {
    return downloadModel(strongModel, onProgress: onProgress);
  }

  Future<String> downloadRecommendedModel({
    void Function(double progress)? onProgress,
  }) async {
    final gpu = await _controller.detectGpu();
    // Prefer the 1.53 GB 4B build on capable phones; fall back to the 1.12 GB
    // compact model when free RAM is low. The 2.5 GB build remains opt-in.
    final lowMemory = gpu.freeRamBytes < 4 * 1024 * 1024 * 1024;
    return downloadModel(
      lowMemory ? compactModel : compressedStrongModel,
      onProgress: onProgress,
    );
  }

  Future<String> downloadCompressedStrongModel({
    void Function(double progress)? onProgress,
  }) {
    return downloadModel(compressedStrongModel, onProgress: onProgress);
  }

  Future<String> downloadCompactModel({
    void Function(double progress)? onProgress,
  }) {
    return downloadModel(compactModel, onProgress: onProgress);
  }

  Future<String> downloadModel(
    LocalAIModelSpec model, {
    void Function(double progress)? onProgress,
  }) async {
    if (_downloading) {
      throw StateError('تنزيل النموذج جارٍ بالفعل.');
    }

    final target = File(await _storedPath(model));
    final temp = File(target.path + '.part');
    await target.parent.create(recursive: true);

    _downloading = true;
    _downloadProgress = 0;
    onProgress?.call(0);

    try {
      var existing = await temp.exists() ? await temp.length() : 0;
      final request = http.Request('GET', Uri.parse(model.url))
        ..headers['Accept'] = 'application/octet-stream';

      if (existing > 0) {
        request.headers['Range'] =
            'bytes=' + existing.toString() + '-';
      }

      final response = await _client
          .send(request)
          .timeout(const Duration(minutes: 30));
      if (response.statusCode != 200 && response.statusCode != 206) {
        throw HttpException(
          'فشل تنزيل النموذج (' + response.statusCode.toString() + ').',
        );
      }

      if (existing > 0 && response.statusCode == 200) {
        existing = 0;
        await temp.writeAsBytes(const <int>[], flush: true);
      }

      final contentLength = response.contentLength ?? 0;
      final total = contentLength > 0 ? existing + contentLength : 0;
      var received = existing;
      final sink = temp.openWrite(
        mode: existing > 0 ? FileMode.append : FileMode.write,
      );

      try {
        await for (final chunk in response.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            _downloadProgress =
                (received / total).clamp(0, 1).toDouble();
            onProgress?.call(_downloadProgress);
          }
        }
      } finally {
        await sink.close();
      }

      if (total > 0 && received < total) {
        throw StateError('اكتمل الاتصال قبل اكتمال ملف النموذج.');
      }

      final digest = await _sha256(temp);
      if (digest != model.sha256) {
        try {
          await temp.delete();
        } catch (_) {
          // Temporary partial download can already be gone.
        }
        throw StateError('فشل التحقق من سلامة نموذج الذكاء.');
      }

      if (await target.exists()) await target.delete();
      await temp.rename(target.path);
      await loadModel(target.path, model: model);
      _downloadProgress = 1;
      onProgress?.call(1);
      return target.path;
    } finally {
      _downloading = false;
    }
  }

  Future<String> _sha256(File file) async {
    final output = AccumulatorSink<Digest>();
    final input = sha256.startChunkedConversion(output);
    await for (final chunk in file.openRead()) {
      input.add(chunk);
    }
    input.close();
    return output.events.single.toString();
  }

  Future<void> loadModel(
    String path, {
    LocalAIModelSpec? model,
  }) async {
    if (_disposed) {
      throw StateError('خدمة الذكاء الاصطناعي متوقفة.');
    }
    final file = File(path);
    if (!await file.exists()) {
      throw StateError('ملف نموذج الذكاء الاصطناعي غير موجود.');
    }

    final bytes = await file.length();
    if (bytes < 100 * 1024 * 1024) {
      throw StateError('ملف GGUF صغير أو غير مكتمل.');
    }

    if (_loaded) {
      await _controller.stop().catchError((_) {});
      await _controller.dispose();
      _controller = LlamaController();
      _loaded = false;
      _model = null;
    }

    final gpu = await _controller.detectGpu();
    final lowMemory =
        gpu.freeRamBytes < 3 * 1024 * 1024 * 1024;

    await _controller.loadModel(
      modelPath: path,
      threads: lowMemory ? 2 : 4,
      contextSize: lowMemory ? 2048 : 4096,
      gpuLayers: lowMemory ? 0 : gpu.recommendedGpuLayers,
    );

    _modelPath = path;
    _model = model;
    _loaded = true;
  }

  Future<String> generateChat({
    required String system,
    required String user,
    int maxTokens = 700,
    double temperature = 0.2,
    void Function(String token)? onToken,
  }) async {
    if (!_loaded) {
      throw StateError(
        'نموذج الذكاء غير جاهز. اضغط «تجهيز النموذج» أولاً.',
      );
    }

    final buffer = StringBuffer();
    final completer = Completer<void>();
    StreamSubscription<String>? subscription;

    subscription = _controller
        .generateChat(
          messages: [
            ChatMessage(role: 'system', content: system),
            ChatMessage(role: 'user', content: user),
          ],
          temperature: temperature,
          maxTokens: maxTokens,
          topP: 0.9,
          topK: 40,
          minP: 0.04,
          repeatPenalty: 1.08,
          frequencyPenalty: 0.05,
          repeatLastN: 128,
          penalizeNewline: false,
        )
        .listen(
          (token) {
            buffer.write(token);
            onToken?.call(token);
          },
          onError: (Object error, StackTrace stack) {
            if (!completer.isCompleted) {
              completer.completeError(error, stack);
            }
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
        );

    try {
      await completer.future;
      final result = _cleanOutput(buffer.toString());
      if (result.isEmpty) {
        throw StateError('النموذج أنهى التوليد دون نص.');
      }
      return result;
    } finally {
      await subscription.cancel();
    }
  }

  String _cleanOutput(String raw) {
    var value = raw
        .replaceAll(RegExp(r'<think>[\s\S]*?</think>', multiLine: true), '')
        .replaceAll('<|im_end|>', '')
        .replaceAll('<|endoftext|>', '')
        .trim();
    return value;
  }

  Future<String> generate({
    required String prompt,
    int maxTokens = 700,
    double temperature = 0.2,
  }) {
    return generateChat(
      system: 'أنت مساعد دراسة دقيق. أجب بالعربية ولا تخمّن.',
      user: prompt,
      maxTokens: maxTokens,
      temperature: temperature,
    );
  }

  Future<void> stop() => _controller.stop();

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _controller.stop().catchError((_) {});
    await _controller.dispose();
    _loaded = false;
    _model = null;
    _client.close();
  }
}
