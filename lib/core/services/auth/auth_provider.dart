import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_service.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());
final authUserProvider = FutureProvider<AuthUser?>((ref) async {
  final service = ref.watch(authServiceProvider);
  if (await service.token() == null) return null;
  try {
    return await service.me();
  } catch (_) {
    await service.logout();
    return null;
  }
});
