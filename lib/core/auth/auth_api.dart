import 'dart:convert';

import 'package:http/http.dart' as http;

class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.email,
    required this.emailVerified,
    required this.expiresIn,
  });

  final String accessToken;
  final String refreshToken;
  final String userId;
  final String email;
  final bool emailVerified;
  final int expiresIn;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final user = Map<String, dynamic>.from(json['user'] as Map);
    return AuthSession(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
      userId: user['id'].toString(),
      email: user['email'] as String,
      emailVerified: user['emailVerified'] as bool? ?? false,
      expiresIn: json['expiresIn'] as int? ?? 900,
    );
  }
}

class AuthApi {
  AuthApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _uri(String baseUrl, String path) {
    final base = baseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$base$path');
  }

  Future<AuthSession> register(String baseUrl, String email, String password) =>
      _sessionRequest(baseUrl, '/v1/auth/register', email, password);

  Future<AuthSession> login(String baseUrl, String email, String password) =>
      _sessionRequest(baseUrl, '/v1/auth/login', email, password);

  Future<AuthSession> _sessionRequest(
    String baseUrl,
    String path,
    String email,
    String password,
  ) async {
    _requireUrl(baseUrl);
    final normalizedEmail = email.trim().toLowerCase();
    final at = normalizedEmail.indexOf('@');
    if (at <= 0 || at >= normalizedEmail.length - 1 || normalizedEmail.substring(at + 1).contains('@')) {
      throw const AuthApiException('أدخل بريداً إلكترونياً صالحاً.');
    }
    if (password.length < 8) {
      throw const AuthApiException('كلمة المرور يجب أن تكون 8 محارف على الأقل.');
    }
    final response = await _client
        .post(
          _uri(baseUrl, path),
          headers: const {'content-type': 'application/json'},
          body: jsonEncode({
            'email': normalizedEmail,
            'password': password,
          }),
        )
        .timeout(const Duration(seconds: 15));
    return _parseSession(response);
  }

  Future<AuthSession> googleLogin(String baseUrl, String idToken) async {
    _requireUrl(baseUrl);
    final response = await _client.post(
      _uri(baseUrl, '/v1/auth/google'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({'idToken': idToken}),
    ).timeout(const Duration(seconds: 20));
    return _parseSession(response);
  }

  Future<AuthSession> refresh(String baseUrl, String refreshToken) async {
    _requireUrl(baseUrl);
    final response = await _client
        .post(
          _uri(baseUrl, '/v1/auth/refresh'),
          headers: const {'content-type': 'application/json'},
          body: jsonEncode({'refreshToken': refreshToken}),
        )
        .timeout(const Duration(seconds: 15));
    return _parseSession(response);
  }

  Future<void> logout(
    String baseUrl,
    String accessToken,
    String refreshToken,
  ) async {
    _requireUrl(baseUrl);
    await _client
        .post(
          _uri(baseUrl, '/v1/auth/logout'),
          headers: {
            'content-type': 'application/json',
            'authorization': 'Bearer $accessToken',
          },
          body: jsonEncode({'refreshToken': refreshToken}),
        )
        .timeout(const Duration(seconds: 15));
  }

  Future<Map<String, dynamic>> me(String baseUrl, String accessToken) async {
    _requireUrl(baseUrl);
    final response = await _client
        .get(
          _uri(baseUrl, '/v1/auth/me'),
          headers: {'authorization': 'Bearer $accessToken'},
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw AuthApiException(_message(response));
    }
    return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  }

  AuthSession _parseSession(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthApiException(_message(response));
    }
    return AuthSession.fromJson(
      Map<String, dynamic>.from(jsonDecode(response.body) as Map),
    );
  }

  String _message(http.Response response) {
    try {
      final body = jsonDecode(response.body) as Map;
      switch (body['error']) {
        case 'EMAIL_EXISTS':
          return 'هذا البريد مسجل مسبقاً.';
        case 'INVALID_LOGIN':
          return 'البريد أو كلمة المرور غير صحيحة.';
        case 'TOO_MANY_ATTEMPTS':
          return 'محاولات كثيرة. حاول لاحقاً.';
        case 'GOOGLE_SIGN_IN_NOT_CONFIGURED':
          return 'تسجيل Google غير مهيأ على الخادم.';
        case 'INVALID_GOOGLE_TOKEN':
        case 'INVALID_GOOGLE_IDENTITY':
          return 'تعذر التحقق من حساب Google.';
        case 'EMAIL_LINK_CONFLICT':
          return 'هذا البريد مرتبط بحساب Google آخر.';
        case 'INVALID_CREDENTIALS':
          return 'البريد أو كلمة المرور غير صالحة.';
        default:
          return 'تعذر الاتصال بخادم الحساب (' +
              response.statusCode.toString() +
              ').';
      }
    } catch (_) {
      return 'تعذر الاتصال بخادم الحساب (' +
          response.statusCode.toString() +
          ').';
    }
  }

  void _requireUrl(String baseUrl) {
    final value = baseUrl.trim();
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      throw const AuthApiException('أدخل رابط خادم صالحاً.');
    }
    final host = uri.host.toLowerCase();
    final localHttp =
        uri.scheme == 'http' &&
        (host == 'localhost' ||
            host == '127.0.0.1' ||
            host == '10.0.2.2' ||
            host == '::1');
    if (uri.scheme != 'https' && !localHttp) {
      throw const AuthApiException(
        'اتصال الحساب يتطلب HTTPS. HTTP مسموح فقط للخادم المحلي أثناء التطوير.',
      );
    }
  }

  void dispose() => _client.close();
}

class AuthApiException implements Exception {
  const AuthApiException(this.message);
  final String message;
  @override
  String toString() => message;
}
).hasMatch(normalizedEmail)) {
      throw const AuthApiException('أدخل بريداً إلكترونياً صالحاً.');
    }
    if (password.length < 8) {
      throw const AuthApiException('كلمة المرور يجب أن تكون 8 محارف على الأقل.');
    }
    final response = await _client
        .post(
          _uri(baseUrl, path),
          headers: const {'content-type': 'application/json'},
          body: jsonEncode({
            'email': email.trim().toLowerCase(),
            'password': password,
          }),
        )
        .timeout(const Duration(seconds: 15));
    return _parseSession(response);
  }

  Future<AuthSession> googleLogin(String baseUrl, String idToken) async {
    _requireUrl(baseUrl);
    final response = await _client.post(
      _uri(baseUrl, '/v1/auth/google'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({'idToken': idToken}),
    ).timeout(const Duration(seconds: 20));
    return _parseSession(response);
  }

  Future<AuthSession> refresh(String baseUrl, String refreshToken) async {
    _requireUrl(baseUrl);
    final response = await _client
        .post(
          _uri(baseUrl, '/v1/auth/refresh'),
          headers: const {'content-type': 'application/json'},
          body: jsonEncode({'refreshToken': refreshToken}),
        )
        .timeout(const Duration(seconds: 15));
    return _parseSession(response);
  }

  Future<void> logout(
    String baseUrl,
    String accessToken,
    String refreshToken,
  ) async {
    _requireUrl(baseUrl);
    await _client
        .post(
          _uri(baseUrl, '/v1/auth/logout'),
          headers: {
            'content-type': 'application/json',
            'authorization': 'Bearer $accessToken',
          },
          body: jsonEncode({'refreshToken': refreshToken}),
        )
        .timeout(const Duration(seconds: 15));
  }

  Future<Map<String, dynamic>> me(String baseUrl, String accessToken) async {
    _requireUrl(baseUrl);
    final response = await _client
        .get(
          _uri(baseUrl, '/v1/auth/me'),
          headers: {'authorization': 'Bearer $accessToken'},
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw AuthApiException(_message(response));
    }
    return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  }

  AuthSession _parseSession(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthApiException(_message(response));
    }
    return AuthSession.fromJson(
      Map<String, dynamic>.from(jsonDecode(response.body) as Map),
    );
  }

  String _message(http.Response response) {
    try {
      final body = jsonDecode(response.body) as Map;
      switch (body['error']) {
        case 'EMAIL_EXISTS':
          return 'هذا البريد مسجل مسبقاً.';
        case 'INVALID_LOGIN':
          return 'البريد أو كلمة المرور غير صحيحة.';
        case 'TOO_MANY_ATTEMPTS':
          return 'محاولات كثيرة. حاول لاحقاً.';
        case 'GOOGLE_SIGN_IN_NOT_CONFIGURED':
          return 'تسجيل Google غير مهيأ على الخادم.';
        case 'INVALID_GOOGLE_TOKEN':
        case 'INVALID_GOOGLE_IDENTITY':
          return 'تعذر التحقق من حساب Google.';
        case 'EMAIL_LINK_CONFLICT':
          return 'هذا البريد مرتبط بحساب Google آخر.';
        case 'INVALID_CREDENTIALS':
          return 'البريد أو كلمة المرور غير صالحة.';
        default:
          return 'تعذر الاتصال بخادم الحساب (' +
              response.statusCode.toString() +
              ').';
      }
    } catch (_) {
      return 'تعذر الاتصال بخادم الحساب (' +
          response.statusCode.toString() +
          ').';
    }
  }

  void _requireUrl(String baseUrl) {
    final value = baseUrl.trim();
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      throw const AuthApiException('أدخل رابط خادم صالحاً.');
    }
    final host = uri.host.toLowerCase();
    final localHttp =
        uri.scheme == 'http' &&
        (host == 'localhost' ||
            host == '127.0.0.1' ||
            host == '10.0.2.2' ||
            host == '::1');
    if (uri.scheme != 'https' && !localHttp) {
      throw const AuthApiException(
        'اتصال الحساب يتطلب HTTPS. HTTP مسموح فقط للخادم المحلي أثناء التطوير.',
      );
    }
  }

  void dispose() => _client.close();
}

class AuthApiException implements Exception {
  const AuthApiException(this.message);
  final String message;
  @override
  String toString() => message;
}
