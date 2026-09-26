import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/database_provider.dart';
import '../../core/services/security/security_audit_service.dart';

class SecurityScreen extends ConsumerStatefulWidget {
  const SecurityScreen({super.key});
  @override
  ConsumerState<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends ConsumerState<SecurityScreen> {
  bool running = false;
  SecurityAuditResult? result;
  Future<void> scan() async {
    setState(() => running = true);
    try {
      final r = await SecurityAuditService(ref.read(databaseProvider))
          .scanCurriculumFiles();
      if (mounted) setState(() => result = r);
    } finally {
      if (mounted) setState(() => running = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('فحص الأمان')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'هذا الفحص يتحقق فعلياً من وجود ملفات المنهاج، ترويسة PDF، وحالة SHA-256 المسجلة. لا يدّعي أنه مضاد فيروسات للنظام كله.',
            ),
          ),
        ),
        FilledButton.icon(
          onPressed: running ? null : scan,
          icon: const Icon(Icons.shield_outlined),
          label: Text(running ? 'جاري الفحص…' : 'فحص ملفات المنهاج الآن'),
        ),
        if (result != null)
          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('الملفات المفحوصة'),
                  trailing: Text(result!.checked.toString()),
                ),
                ListTile(
                  title: const Text('سليمة حسب التحقق'),
                  trailing: Text(result!.ok.toString()),
                ),
                ListTile(
                  title: const Text('مفقودة'),
                  trailing: Text(result!.missing.toString()),
                ),
                ListTile(
                  title: const Text('فشل التحقق'),
                  trailing: Text(result!.failed.toString()),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
