import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:llama_flutter_android/llama_flutter_android.dart';
import 'package:path_provider/path_provider.dart';

class LocalLLMService {
  LocalLLMService({http.Client? client}) : _client = client ?? http.Client();

  static const defaultModelName = 'qwen2.5-1.5b-instruct-q4_k_m.gguf';
  static const defaultModelUrl =
      'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf?download=true';
  static const defaultModelSha256 =
      '6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e';

  final LlamaController _controller = LlamaController();
  final http.Client _client = http.Client();

  bool _loaded = false;
  bool _downloading = false;
  double _downloadProgress = 0;
  String? _modelPath;

  bool get isLoaded => _loaded;
  bool get isDownloading => _downloading;
  double get downloadProgress => _downloadProgress;
  String? get modelPath => _modelPath;

  Future<String> _storedPath() async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path + '/' + defaultModelName;
  }

  Future<bool> hasStoredModel() async {
    final path = await _storedPath();
    final file = File(path);
    return file.exists() && await file.length() > 100 * 1024 * 1024;
  }

  Future<bool> loadStoredModel() async {
    final path = await _storedPath();
    if (!await hasStoredModel()) return false;
    await loadModel(path);
    return true;
  }

  Future<String> pickModel({void Function(double progress)? onProgress}) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['gguf'],
    );
    if (picked == null || picked.files.isEmpty) {
      throw StateError('لم يتم اختيار ملف نموذج.');
    }

    final sourcePath = picked.files.single.path;
    final target = File(await _storedPath());
    await target.parent.create(recursive: true);

    if (sourcePath != null) {
      final source = File(sourcePath);
      final total = await source.length();
      var copied = 0;
      await target.writeAsBytes(const <int>[], flush: true);
      await for (final chunk in source.openRead()) {
        await target.writeAsBytes(chunk, mode: FileMode.append);
        copied += chunk.length;
        onProgress?.call(total == 0 ? 0 : copied / total);
      }
    } else {
      final bytes = await picked.files.single.readAsBytes();
      await target.writeAsBytes(bytes, flush: true);
      onProgress?.call(1);
    }

    await loadModel(target.path);
    return target.path;
  }

  Future<String> downloadDefaultModel({
    void Function(double progress)? onProgress,
  }) async {
    if (_downloading) throw StateError('تنزيل النموذج جارٍ بالفعل.');
    final target = File(await _storedPath());
    final temp = File(target.path + '.part');
    await target.parent.create(recursive: true);

    _downloading = true;
    _downloadProgress = 0;
    onProgress?.call(0);
    try {
      var existing = await temp.exists() ? await temp.length() : 0;
      final request = http.Request('GET', Uri.parse(defaultModelUrl));
      request.headers['Accept'] = 'application/octet-stream';
      if (existing > 0) request.headers['Range'] = 'bytes=' + existing.toString() + '-';

      final response = await _client.send(request);
      if (response.statusCode != 200 && response.statusCode != 206) {
        throw HttpException('فشل تنزيل النموذج (' + response.statusCode.toString() + ').');
      }

      if (existing > 0 && response.statusCode == 200) {
        existing = 0;
        await temp.writeAsBytes(const <int>[], flush: true);
      }

      final contentLength = response.contentLength ?? 0;
      final total = existing + contentLength;
      final sink = temp.openWrite(
        mode: existing > 0 ? FileMode.append : FileMode.write,
      );
      await response.stream.forEach(sink.add);
      await sink.close();

      final received = await temp.length();
      if (total > 0) {
        _downloadProgress = (received / total).clamp(0, 1).toDouble();
        onProgress?.call(_downloadProgress);
      }

      final digest = await _sha256(temp);
      if (digest != defaultModelSha256) {
        await temp.delete().catchError((_) {});
        throw StateError('تم تنزيل ملف نموذج غير مطابق للتحقق الأمني.');
      }
      if (await target.exists()) await target.delete();
      await temp.rename(target.path);
      await loadModel(target.path);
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

  Future<void> loadModel(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw StateError('ملف نموذج الذكاء الاصطناعي غير موجود.');
    }
    final bytes = await file.length();
    if (bytes < 100 * 1024 * 1024) {
      throw StateError('ملف GGUF صغير أو غير مكتمل.');
    }

    if (_loaded) {
      await _controller.stop();
      await _controller.dispose();
      _loaded = false;
    }

    final gpu = await _controller.detectGpu();
    final lowMemory = gpu.freeRamBytes < 3 * 1024 * 1024 * 1024;
    await _controller.loadModel(
      modelPath: path,
      threads: lowMemory ? 2 : 4,
      contextSize: lowMemory ? 2048 : 4096,
      gpuLayers: lowMemory ? 0 : gpu.recommendedGpuLayers,
    );
    _modelPath = path;
    _loaded = true;
  }

  Future<String> generateChat({
    required String system,
    required String user,
    int maxTokens = 700,
    double temperature = 0.2,
  }) async {
    if (!_loaded) {
      throw StateError('نموذج الذكاء غير جاهز. استخدم «تجهيز النموذج» أولاً.');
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
          maxTokens: maxTokens,
          temperature: temperature,
          topP: 0.9,
          topK: 40,
          minP: 0.04,
          repeatPenalty: 1.08,
          frequencyPenalty: 0.05,
          repeatLastN: 128,
          penalizeNewline: false,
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
      final result = buffer.toString().trim();
      if (result.isEmpty) {
        throw StateError('النموذج أنهى التوليد دون نص.');
      }
      return result;
    } finally {
      await subscription.cancel();
    }
  }

  Future<String> generate({
    required String prompt,
    int maxTokens = 700,
    double temperature = 0.2,
  }) => generateChat(
        system: 'أنت مساعد دراسة دقيق. أجب بالعربية ولا تخمّن.',
        user: prompt,
        maxTokens: maxTokens,
        temperature: temperature,
      );

  Future<void> stop() => _controller.stop();

  Future<void> dispose() async {
    if (_loaded) {
      await _controller.stop().catchError((_) {});
      await _controller.dispose();
      _loaded = false;
    }
    _client.close();
  }
}
