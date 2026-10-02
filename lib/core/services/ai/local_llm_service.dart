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
  LocalLLMService({http.Client? client}) : _client = client ?? http.Client();

  static const strongModel = LocalAIModelSpec(
    id: 'qwen3-4b-q4_k_m',
    name: 'Qwen3 4B • Q4_K_M',
    fileName: 'Qwen3-4B-Q4_K_M.gguf',
    url: 'https://huggingface.co/Qwen/Qwen3-4B-GGUF/resolve/main/Qwen3-4B-Q4_K_M.gguf?download=true',
    sha256: '7485fe6f11af29433bc51cab58009521f205840f5b4ae3a32fa7f92e8534fdf5',
    sizeLabel: '2.5 GB',
    description: 'الخيار الأقوى للتفسير والاستدلال، ويحتاج مساحة وذاكرة أكبر.',
  );

  static const compactModel = LocalAIModelSpec(
    id: 'qwen2.5-1.5b-q4_k_m',
    name: 'Qwen2.5 1.5B • Q4_K_M',
    fileName: 'qwen2.5-1.5b-instruct-q4_k_m.gguf',
    url: 'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf?download=true',
    sha256: '6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e',
    sizeLabel: '1.12 GB',
    description: 'الخيار الأخف للأجهزة محدودة الذاكرة.',
  );

  static const models = <LocalAIModelSpec>[strongModel, compactModel];

  LlamaController? _controller;
  bool _controllerInitialized = false;
  LlamaController get _llamaController => _controller ??= LlamaController();
  final http.Client _client;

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

  Future<bool> hasStoredModel([LocalAIModelSpec model = strongModel]) async {
    final file = File(await _storedPath(model));
    return await file.exists() && await file.length() > 100 * 1024 * 1024;
  }

  Future<bool> loadStoredModel([LocalAIModelSpec model = strongModel]) async {
    final path = await _storedPath(model);
    if (!await hasStoredModel(model)) return false;
    await loadModel(path, model: model);
    return true;
  }

  Future<bool> loadAnyStoredModel() async {
    if (await hasStoredModel(strongModel)) {
      await loadStoredModel(strongModel);
      return true;
    }
    if (await hasStoredModel(compactModel)) {
      await loadStoredModel(compactModel);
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

  static const int _maxCustomModelBytes = 5 * 1024 * 1024 * 1024;
  static const int _maxDownloadedModelBytes = 4 * 1024 * 1024 * 1024;

  Future<String> pickModel({void Function(double progress)? onProgress}) async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['gguf'],
    );
    if (picked == null) {
      throw StateError('لم يتم اختيار ملف نموذج.');
    }

    final sourcePath = picked.path;
    if (sourcePath == null || sourcePath.isEmpty) {
      throw StateError('تعذر الوصول إلى مسار ملف النموذج على الجهاز.');
    }

    final source = File(sourcePath);
    final total = await source.length();
    if (total < 100 * 1024 * 1024 || total > _maxCustomModelBytes) {
      throw StateError('حجم نموذج GGUF غير مسموح.');
    }

    final header = await source
        .openRead(0, 4)
        .fold<List<int>>(<int>[], (bytes, chunk) => bytes..addAll(chunk));
    if (header.length != 4 || String.fromCharCodes(header) != 'GGUF') {
      throw StateError('ملف النموذج ليس GGUF صالحاً.');
    }

    final targetDirectory = await getApplicationDocumentsDirectory();
    await targetDirectory.create(recursive: true);
    final target = File(targetDirectory.path + '/custom-model.gguf');
    final temp = File(target.path + '.part');
    var copied = 0;
    final sink = temp.openWrite();

    try {
      await for (final chunk in source.openRead()) {
        sink.add(chunk);
        copied += chunk.length;
        onProgress?.call(copied / total);
      }
    } finally {
      await sink.close();
    }

    try {
      if (await target.exists()) await target.delete();
      await temp.rename(target.path);
      await loadModel(target.path);
      return target.path;
    } catch (_) {
      if (await temp.exists()) await temp.delete();
      if (await target.exists()) await target.delete();
      rethrow;
    }
  }

  Future<String> downloadDefaultModel({
    void Function(double progress)? onProgress,
  }) {
    return downloadModel(strongModel, onProgress: onProgress);
  }

  Future<String> downloadRecommendedModel({
    void Function(double progress)? onProgress,
  }) async {
    _controllerInitialized = true;
    _controllerInitialized = true;
    final gpu = await _llamaController.detectGpu();
    final compact = gpu.freeRamBytes < 5 * 1024 * 1024 * 1024;
    return downloadModel(
      compact ? compactModel : strongModel,
      onProgress: onProgress,
    );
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
      if (existing > _maxDownloadedModelBytes) {
        await temp.delete();
        existing = 0;
      }
      final request = http.Request('GET', Uri.parse(model.url))
        ..headers['Accept'] = 'application/octet-stream';

      if (existing > 0) {
        request.headers['Range'] = 'bytes=' + existing.toString() + '-';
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
      if (contentLength > 0 &&
          existing + contentLength > _maxDownloadedModelBytes) {
        throw StateError('حجم نموذج الذكاء يتجاوز الحد الآمن.');
      }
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
            _downloadProgress = (received / total).clamp(0, 1).toDouble();
            onProgress?.call(_downloadProgress);
          }
        }
      } finally {
        await sink.close();
      }

      if (received > _maxDownloadedModelBytes) {
        throw StateError('حجم نموذج الذكاء يتجاوز الحد الآمن.');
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

  Future<void> loadModel(String path, {LocalAIModelSpec? model}) async {
    final file = File(path);
    if (!await file.exists()) {
      throw StateError('ملف نموذج الذكاء الاصطناعي غير موجود.');
    }

    final bytes = await file.length();
    if (bytes < 100 * 1024 * 1024 || bytes > _maxCustomModelBytes) {
      throw StateError('حجم ملف GGUF غير مسموح أو الملف غير مكتمل.');
    }
    final header = await file
        .openRead(0, 4)
        .fold<List<int>>(<int>[], (bytes, chunk) => bytes..addAll(chunk));
    if (header.length != 4 || String.fromCharCodes(header) != 'GGUF') {
      throw StateError('ملف النموذج ليس GGUF صالحاً.');
    }
    if (model != null) {
      final digest = await _sha256(file);
      if (digest != model.sha256) {
        throw StateError('فشل التحقق من سلامة نموذج الذكاء.');
      }
    }

    if (_loaded) {
      // Keep the controller reusable: disposing it here would make later model
      // switches fail because the same controller instance is reused.
      try {
        await _llamaController.stop();
      } catch (error) {
        throw StateError(
          'تعذر إيقاف نموذج الذكاء الحالي بأمان: ' + error.toString(),
        );
      }
      _loaded = false;
      _modelPath = null;
      _model = null;
    }

    final gpu = await _llamaController.detectGpu();
    final lowMemory = gpu.freeRamBytes < 3 * 1024 * 1024 * 1024;

    await _llamaController.loadModel(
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
      throw StateError('نموذج الذكاء غير جاهز. اضغط «تجهيز النموذج» أولاً.');
    }

    final buffer = StringBuffer();
    final completer = Completer<void>();
    StreamSubscription<String>? subscription;

    subscription = _llamaController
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

  Future<void> stop() async {
    if (!_controllerInitialized) return;
    await _llamaController.stop();
  }

  Future<void> dispose() async {
    Object? stopError;
    StackTrace? stopStack;
    try {
      if (_loaded) {
        try {
          await _llamaController.stop();
        } catch (error, stack) {
          stopError = error;
          stopStack = stack;
        }
      }
    } finally {
      if (Platform.isAndroid && _controllerInitialized) {
        await _controller?.dispose();
        _controller = null;
      }
      _controllerInitialized = false;
      _loaded = false;
      _model = null;
      _client.close();
    }
    if (stopError != null) {
      Error.throwWithStackTrace(stopError!, stopStack!);
    }
  }
}
