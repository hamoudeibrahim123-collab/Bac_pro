import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_api.dart';

const _defaultApiUrl = String.fromEnvironment('BAC_PRO_API_URL');

class AuthState {
  const AuthState({
    this.loading = false,
    this.userId,
    this.email,
    this.emailVerified = false,
    this.error,
  });

  final bool loading;
  final String? userId;
  final String? email;
  final bool emailVerified;
  final String? error;

  bool get isAuthenticated => userId != null && email != null;

  AuthState copyWith({
    bool? loading,
    String? userId,
    String? email,
    bool? emailVerified,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      loading: loading ?? this.loading,
      userId: userId ?? this.userId,
      email: email ?? this.email,
      emailVerified: emailVerified ?? this.emailVerified,
      error: clearError ? null : error ?? this.error,
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final repository = AuthRepository();
  ref.onDispose(repository.dispose);
  return repository;
});

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AuthRepository {
  AuthRepository({AuthApi? api, FlutterSecureStorage? secureStorage})
    : _api = api ?? AuthApi(),
      _secureStorage = secureStorage ?? const FlutterSecureStorage();

  final AuthApi _api;
  final FlutterSecureStorage _secureStorage;

  static const _apiUrlKey = 'bac_pro_api_url';
  static const _accessKey = 'bac_pro_access_token';
  static const _refreshKey = 'bac_pro_refresh_token';
  static const _userIdKey = 'bac_pro_user_id';
  static const _emailKey = 'bac_pro_email';

  Future<String> apiUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_apiUrlKey) ?? _defaultApiUrl;
  }

  Future<void> setApiUrl(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _apiUrlKey,
      value.trim().replaceFirst(RegExp(r'/+$'), ''),
    );
  }

  Future<AuthSession> login(String email, String password) async {
    final session = await _api.login(await apiUrl(), email, password);
    await _save(session);
    return session;
  }

  Future<AuthSession> register(String email, String password) async {
    final session = await _api.register(await apiUrl(), email, password);
    await _save(session);
    return session;
  }

  Future<AuthSession?> restore() async {
    final refresh = await _secureStorage.read(key: _refreshKey);
    if (refresh == null || refresh.isEmpty) return null;
    try {
      final session = await _api.refresh(await apiUrl(), refresh);
      await _save(session);
      return session;
    } catch (_) {
      await clear();
      return null;
    }
  }

  Future<void> logout() async {
    final access = await _secureStorage.read(key: _accessKey);
    final refresh = await _secureStorage.read(key: _refreshKey);
    if (access != null && refresh != null) {
      try {
        await _api.logout(await apiUrl(), access, refresh);
      } catch (_) {}
    }
    await clear();
  }

  Future<void> _save(AuthSession session) async {
    await _secureStorage.write(key: _accessKey, value: session.accessToken);
    await _secureStorage.write(key: _refreshKey, value: session.refreshToken);
    await _secureStorage.write(key: _userIdKey, value: session.userId);
    await _secureStorage.write(key: _emailKey, value: session.email);
  }

  Future<void> clear() async {
    await _secureStorage.delete(key: _accessKey);
    await _secureStorage.delete(key: _refreshKey);
    await _secureStorage.delete(key: _userIdKey);
    await _secureStorage.delete(key: _emailKey);
  }

  void dispose() => _api.dispose();
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future<void>.microtask(_restore);
    return const AuthState();
  }

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  Future<void> _restore() async {
    state = state.copyWith(loading: true, clearError: true);
    final session = await _repository.restore();
    if (session == null) {
      state = const AuthState();
    } else {
      state = AuthState(
        userId: session.userId,
        email: session.email,
        emailVerified: session.emailVerified,
      );
    }
  }

  Future<void> setApiUrl(String value) => _repository.setApiUrl(value);

  Future<bool> login(String email, String password) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final session = await _repository.login(email, password);
      state = AuthState(
        userId: session.userId,
        email: session.email,
        emailVerified: session.emailVerified,
      );
      return true;
    } catch (e) {
      state = AuthState(error: e.toString());
      return false;
    }
  }

  Future<bool> register(String email, String password) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final session = await _repository.register(email, password);
      state = AuthState(
        userId: session.userId,
        email: session.email,
        emailVerified: session.emailVerified,
      );
      return true;
    } catch (e) {
      state = AuthState(error: e.toString());
      return false;
    }
  }

  Future<void> logout() async {
    state = state.copyWith(loading: true, clearError: true);
    await _repository.logout();
    state = const AuthState();
  }
}
