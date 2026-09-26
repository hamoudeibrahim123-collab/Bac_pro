import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_repository.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _server = TextEditingController();
  bool _register = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _loadServer();
  }

  Future<void> _loadServer() async {
    final url = await ref.read(authRepositoryProvider).apiUrl();
    if (mounted) _server.text = url;
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _server.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final server = _server.text.trim();
    if (server.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل رابط خادم الحساب أولاً.')),
      );
      return;
    }
    await ref.read(authProvider.notifier).setApiUrl(server);
    final ok = _register
        ? await ref
              .read(authProvider.notifier)
              .register(_email.text, _password.text)
        : await ref
              .read(authProvider.notifier)
              .login(_email.text, _password.text);
    if (!mounted) return;
    final error = ref.read(authProvider).error;
    if (ok) {
      Navigator.of(context).pop();
    } else if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    return Scaffold(
      appBar: AppBar(title: Text(_register ? 'إنشاء حساب' : 'تسجيل الدخول')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  const Icon(Icons.lock_outline, size: 48),
                  const SizedBox(height: 10),
                  Text(
                    'الحساب اختياري',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'يمكنك استخدام Bac Pro محلياً وبدون حساب. الحساب يضيف المزامنة والوصول الآمن إلى بياناتك من أجهزتك.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _server,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'رابط الخادم',
              hintText: 'https://api.example.com',
              prefixIcon: Icon(Icons.dns_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'البريد الإلكتروني',
              prefixIcon: Icon(Icons.email_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: _obscure,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(
              labelText: 'كلمة المرور',
              prefixIcon: const Icon(Icons.password_outlined),
              suffixIcon: IconButton(
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text('الحد الأدنى لكلمة المرور: 8 محارف.'),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: auth.loading
                ? null
                : () async {
                    await ref
                        .read(authProvider.notifier)
                        .setApiUrl(_server.text.trim());
                    final ok = await ref
                        .read(authProvider.notifier)
                        .googleLogin();
                    if (!mounted) return;
                    final error = ref.read(authProvider).error;
                    if (ok) {
                      Navigator.of(context).pop();
                    } else if (error != null) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(error)));
                    }
                  },
            icon: const Icon(Icons.account_circle_outlined),
            label: const Text('الدخول باستخدام Google'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: auth.loading ? null : _submit,
            child: auth.loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_register ? 'إنشاء الحساب' : 'دخول'),
          ),
          TextButton(
            onPressed: auth.loading
                ? null
                : () => setState(() => _register = !_register),
            child: Text(_register ? 'لدي حساب بالفعل' : 'إنشاء حساب جديد'),
          ),
          if (auth.error != null)
            Text(
              auth.error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    );
  }
}
