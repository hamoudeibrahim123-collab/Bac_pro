import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app.dart';
import '../ai/ai_screen.dart';
import '../curriculum/curriculum_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(child: Column(children: [
            const ListTile(
              leading: Icon(Icons.palette_outlined),
              title: Text('المظهر'),
              subtitle: Text('اختيار الوضع الفاتح أو الداكن أو حسب النظام'),
            ),
            RadioListTile<ThemeMode>(value: ThemeMode.system, groupValue: mode, onChanged: (v) { if (v != null) ref.read(themeModeProvider.notifier).setMode(v); }, title: const Text('النظام')),
            RadioListTile<ThemeMode>(value: ThemeMode.light, groupValue: mode, onChanged: (v) { if (v != null) ref.read(themeModeProvider.notifier).setMode(v); }, title: const Text('فاتح')),
            RadioListTile<ThemeMode>(value: ThemeMode.dark, groupValue: mode, onChanged: (v) { if (v != null) ref.read(themeModeProvider.notifier).setMode(v); }, title: const Text('داكن')),
          ])),
          const SizedBox(height: 12),
          Card(child: Column(children: [
            ListTile(
              leading: const Icon(Icons.psychology_outlined),
              title: const Text('الذكاء الاصطناعي المحلي'),
              subtitle: const Text('إدارة نموذج GGUF وتشغيل أدوات الذكاء المحلي.'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AIScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('مصادر المنهاج'),
              subtitle: const Text('استيراد ملفات PDF وربطها بالمواد والدروس.'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CurriculumScreen())),
            ),
          ])),
          const SizedBox(height: 12),
          const Card(child: ListTile(
            leading: Icon(Icons.backup_outlined),
            title: Text('النسخ الاحتياطي'),
            subtitle: Text('سيتم تفعيل تصدير واستيراد قاعدة البيانات بعد اكتمال طبقة البيانات.'),
          )),
          const SizedBox(height: 12),
          const Card(child: ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Bac Pro'),
            subtitle: Text('نظام الدراسة الذكي الشامل'),
          )),
        ],
      ),
    );
  }
}
