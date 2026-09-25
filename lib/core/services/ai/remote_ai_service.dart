import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../auth/auth_repository.dart';

class RemoteAIService {
  RemoteAIService(this.authRepository, {http.Client? client})
      : _client = client ?? http.Client();

  final AuthRepository authRepository;
  final http.Client _client;

  Future<String> generateChat({
    required String system,
    required String user,
    int maxTokens = 700,
    double temperature = 0.2,
    void Function(String token)? onToken,
  }) async {
    final base = (await authRepository.apiUrl()).trim().replaceFirst(
      RegExp(r'/+$'),
      '',
    );
    if (base.isEmpty) {
      throw const RemoteAIException('خدمة الذكاء السحابي غير مهيأة.');
    }

    var accessToken = await authRepository.accessToken();
    if (accessToken == null || accessToken.isEmpty) {
      throw const RemoteAIException(
        'سجّل الدخول لاستخدام الذكاء السحابي عند عدم وجود نموذج محلي.',
      );
    }

    for (var attempt = 0; attempt < 2; attempt++) {
      final response = await _client
          .post(
            Uri.parse(base + '/v1/ai/chat'),
            headers: {
              'content-type': 'application/json',
              'authorization': 'Bearer ' + accessToken,
            },
            body: jsonEncode({
              'system': system,
              'user': user,
              'maxTokens': maxTokens.clamp(64, 1500),
              'temperature': temperature.clamp(0.0, 1.5),
            }),
          )
          .timeout(const Duration(seconds: 60));

      if (response.statusCode == 401 && attempt == 0) {
        final refreshed = await authRepository.restore();
        accessToken = refreshed?.accessToken;
        if (accessToken != null && accessToken.isNotEmpty) {
          continue;
        }
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RemoteAIException(_message(response));
      }

      final json = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
      final content = json['content']?.toString().trim() ?? '';
      if (content.isEmpty) {
        throw const RemoteAIException('خدمة الذكاء السحابي لم تُرجع إجابة.');
      }
      onToken?.call(content);
      return content;
    }

    throw const RemoteAIException('انتهت جلسة الحساب. سجّل الدخول مجدداً.');
  }

  String _message(http.Response response) {
    try {
      final json = jsonDecode(response.body);
      final error = json is Map ? json['detail'] ?? json['error'] : null;
      switch (error?.toString()) {
        case 'AI_NOT_CONFIGURED':
          return 'الذكاء السحابي غير مهيأ على الخادم حالياً.';
        case 'AI_PROVIDER_UNAVAILABLE':
          return 'خدمة الذكاء السحابي غير متاحة حالياً. جرّب لاحقاً أو استخدم نموذجاً محلياً.';
        case 'Authentication required':
        case 'Invalid or expired token':
          return 'انتهت جلسة الحساب. سجّل الدخول مجدداً.';
        default:
          return 'تعذر تشغيل الذكاء السحابي (' + response.statusCode.toString() + ').';
      }
    } catch (_) {
      return 'تعذر تشغيل الذكاء السحابي (' + response.statusCode.toString() + ').';
    }
  }

  Future<void> stop() async {}

  void dispose() => _client.close();
}

class RemoteAIException implements Exception {
  const RemoteAIException(this.message);

  final String message;

  @override
  String toString() => message;
}