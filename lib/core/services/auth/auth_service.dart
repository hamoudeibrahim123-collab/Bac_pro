import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class AuthUser {
  final int id;
  final String email;
  final DateTime createdAt;
  final DateTime? lastLoginAt;
  const AuthUser({
    required this.id,
    required this.email,
    required this.createdAt,
    this.lastLoginAt,
  });
  factory AuthUser.fromJson(Map<String, dynamic> j) => AuthUser(
    id: j['id'] as int,
    email: j['email'] as String,
    createdAt: DateTime.parse(j['created_at'] as String),
    lastLoginAt: j['last_login_at'] == null
        ? null
        : DateTime.parse(j['last_login_at'] as String),
  );
}

class AuthService {
  static const _tokenKey = 'bac_pro_access_token';
  static const apiBaseUrl = String.fromEnvironment(
    'BAC_PRO_API_URL',
    defaultValue: '',
  );
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String get baseUrl => apiBaseUrl.replaceAll(RegExp(r'/$'), '');

  void _requireSecureUrl() {
    if (baseUrl.isEmpty) throw StateError('عنوان خادم الحسابات غير مضبوط.');
    final uri = Uri.tryParse(baseUrl);
    final local =
        uri != null &&
        (uri.host == '10.0.2.2' ||
            uri.host == '127.0.0.1' ||
            uri.host == 'localhost');
    if (uri == null || (uri.scheme != 'https' && !local))
      throw StateError('الاتصال بالحسابات يجب أن يستخدم HTTPS.');
  }

  Future<String?> token() => _storage.read(key: _tokenKey);
  Future<void> logout() => _storage.delete(key: _tokenKey);

  Future<AuthUser> _request(
    String path,
    String method, {
    Map<String, dynamic>? body,
  }) async {
    _requireSecureUrl();
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final t = await token();
    if (t != null) headers['Authorization'] = 'Bearer $t';
    final uri = Uri.parse('$baseUrl$path');
    final response = method == 'GET'
        ? await http.get(uri, headers: headers)
        : await http.post(uri, headers: headers, body: jsonEncode(body));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'تعذر تنفيذ الطلب.';
      try {
        final j = jsonDecode(response.body);
        message = (j['detail'] ?? message).toString();
      } catch (_) {}
      throw StateError(message);
    }
    return AuthUser.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<AuthUser> me() => _request('/auth/me', 'GET');

  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    _requireSecureUrl();
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({
        'email': email.trim().toLowerCase(),
        'password': password,
        'app_version': '1.1.0',
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
      try {
        final j = jsonDecode(response.body);
        message = (j['detail'] ?? message).toString();
      } catch (_) {}
      throw StateError(message);
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    await _storage.write(key: _tokenKey, value: data['access_token'] as String);
    return me();
  }

  Future<AuthUser> register({
    required String email,
    required String password,
  }) async {
    _requireSecureUrl();
    final response = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({
        'email': email.trim().toLowerCase(),
        'password': password,
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'تعذر إنشاء الحساب.';
      try {
        final j = jsonDecode(response.body);
        message = (j['detail'] ?? message).toString();
      } catch (_) {}
      throw StateError(message);
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    await _storage.write(key: _tokenKey, value: data['access_token'] as String);
    return me();
  }
}
