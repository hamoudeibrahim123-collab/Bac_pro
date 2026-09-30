import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class ImageSolutionService {
  const ImageSolutionService();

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
    return text;
  }

  bool supportsPath(String path) {
    final lower = path.toLowerCase();
    return lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp');
  }
}
