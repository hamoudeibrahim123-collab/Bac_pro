import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class VoiceTutorService {
  VoiceTutorService()
      : _speech = stt.SpeechToText(),
        _tts = FlutterTts();

  final stt.SpeechToText _speech;
  final FlutterTts _tts;
  bool _initialized = false;

  Future<bool> initialize() async {
    if (kIsWeb) return false;
    _initialized = await _speech.initialize();
    await _tts.setLanguage('ar');
    await _tts.setSpeechRate(0.48);
    await _tts.setPitch(1.0);
    return _initialized;
  }

  bool get isListening => _speech.isListening;

  Future<bool> listen({
    String localeId = 'ar-SA',
    required void Function(String text, bool finalResult) onResult,
    void Function(String status)? onStatus,
  }) async {
    if (!_initialized && !await initialize()) return false;
    final locales = await _speech.locales();
    final supported = locales.any((locale) => locale.localeId == localeId)
        ? localeId
        : (locales.firstWhere(
              (locale) => locale.localeId.toLowerCase().startsWith('ar'),
              orElse: () => stt.LocaleName('ar-SA', 'Arabic'),
            ).localeId);
    await _speech.listen(
      localeId: supported,
      onResult: (result) => onResult(result.recognizedWords, result.finalResult),
      onSoundLevelChange: (_) {},
    );
    onStatus?.call('listening');
    return true;
  }

  Future<void> stopListening() async {
    await _speech.stop();
  }

  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    if (!_initialized) await initialize();
    await _tts.stop();
    await _tts.speak(text.trim());
  }

  Future<void> stopSpeaking() async {
    await _tts.stop();
  }

  Future<String> transcribe(String audioPath) async {
    throw UnsupportedError(
      'التعرّف على ملف صوتي مسجل مسبقاً يحتاج محركاً يدعم ملفات الصوت. التسجيل الحي متاح عبر VoiceTutorService.listen.',
    );
  }

  Future<String> synthesize(String text) async {
    await speak(text);
    return text;
  }

  Stream<String> streamTranscript(Stream<List<int>> audioChunks) async* {
    await for (final _ in audioChunks) {}
    throw UnsupportedError(
      'البث من ملف صوتي خام غير مدعوم؛ استخدم listen للتعرّف الصوتي الحي.',
    );
  }
}
