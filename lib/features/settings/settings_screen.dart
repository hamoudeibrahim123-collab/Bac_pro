import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app.dart';
import '../../database/database_provider.dart';
import '../../core/services/backup/backup_service.dart';
import '../ai/ai_screen.dart';
import '../curriculum/curriculum_screen.dart';

class SettingsScreen extends ConsumerWidget {
  Future<void> _backup(BuildContext context, WidgetRef ref) async {
    try {
      final file = await BackupService(ref.read(databaseProvider)).exportToFile();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم إنشاء النسخة: ${file.path}')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل النسخ الاحتياطي: $e')),
      );
    }
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('استعادة النسخة'),
        content: const Text('سيتم استبدال بيانات الدراسة الحالية. تابع فقط إذا كان ملف النسخة موثوقاً.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('استعادة')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final restored = await BackupService(ref.read(databaseProvider)).importFromPicker();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(restored ? 'تمت الاستعادة بنجاح.' : 'تم إلغاء اختيار الملف.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشلت الاستعادة: $e')),
      );
    }
  }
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
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('النسخ الاحتياطي'),
                  subtitle: const Text('حفظ واستعادة بيانات الدراسة محلياً بصيغة JSON.'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => _backup(context, ref),
                ),
                ListTile(
                  leading: const Icon(Icons.restore_outlined),
                  title: const Text('استعادة نسخة'),
                  subtitle: const Text('استبدال بيانات التطبيق من ملف نسخة احتياطية.'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => _restore(context, ref),
                ),
              ],
            ),
          ),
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
