import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'ai_engine.dart';

class ImageSolutionService {
  const ImageSolutionService({AIEngine? engine}) : _engine = engine;

  final AIEngine? _engine;

  Future<String> extractText(String imagePath) async {
    final file = File(imagePath);
    if (!await file.exists()) {
      throw ArgumentError.value(imagePath, 'imagePath', 'الصورة غير موجودة.');
    }
    if (!supportsPath(imagePath)) {
      throw ArgumentError.value(imagePath, 'imagePath', 'صيغة الصورة غير مدعومة.');
    }

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final input = InputImage.fromFilePath(imagePath);
      final result = await recognizer.processImage(input);
      return result.text.trim();
    } finally {
      await recognizer.close();
    }
  }

  Future<String> extractAndExplain(String imagePath) async {
    final text = await extractText(imagePath);
    if (text.isEmpty) {
      throw StateError('لم يتم العثور على نص قابل للقراءة في الصورة.');
    }
    final engine = _engine ?? LocalAIEngine();
    return engine.answerFromCurriculum(
      'اشرح محتوى هذه الصورة للطالب، واستخرج المطلوب منها كمسألة أو سؤال إن أمكن، ثم قدّم الحل أو الشرح التعليمي خطوة بخطوة. إذا كان النص غير كافٍ قل ذلك صراحة.',
      text,
    );
  }

  bool supportsPath(String path) {
    final lower = path.toLowerCase();
    return lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp');
  }
}
