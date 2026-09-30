import 'dart:async';

class VoiceTutorService {
  const VoiceTutorService();

  Future<String> transcribe(String audioPath) async {
    throw UnsupportedError(
      'التعرّف الصوتي يحتاج مزود Speech-to-Text أصلياً. لم يتم تشغيل تحويل وهمي داخل التطبيق.',
    );
  }

  Future<String> synthesize(String text) async {
    throw UnsupportedError(
      'تحويل النص إلى صوت يحتاج مزود Text-to-Speech أصلياً. لم يتم تشغيل صوت وهمي داخل التطبيق.',
    );
  }

  Stream<String> streamTranscript(Stream<List<int>> audioChunks) async* {
    await for (final _ in audioChunks) {
      // Reserved integration seam for a native/offline STT engine.
    }
    throw UnsupportedError(
      'مزود Speech-to-Text غير موصول بعد.',
    );
  }
}
