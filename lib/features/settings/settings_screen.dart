import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app.dart';
import '../../core/router/app_router.dart';
import '../../core/auth/auth_repository.dart';
import '../../core/security/secure_file_guard.dart';
import '../../database/database_provider.dart';
import '../../core/services/backup/backup_service.dart';
import '../../core/services/notifications/local_notification_service.dart';

import 'package:shared_preferences/shared_preferences.dart';

final reminderEnabledProvider = FutureProvider<bool>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool('study_reminders_enabled') ?? false;
});

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _backup(BuildContext context, WidgetRef ref) async {
    try {
      await BackupService(ref.read(databaseProvider)).exportToFile();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إنشاء النسخة الاحتياطية بنجاح.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('فشل النسخ الاحتياطي: $e')));
    }
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('استعادة النسخة'),
        content: const Text(
          'سيتم استبدال بيانات الدراسة الحالية. سيتم رفض الملفات غير الصالحة أو الكبيرة.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('استعادة'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final restored = await BackupService(ref.read(databaseProvider))
          .importFromPicker();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            restored ? 'تمت الاستعادة بنجاح.' : 'تم إلغاء اختيار الملف.',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('فشلت الاستعادة: $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final auth = ref.watch(authProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.palette_outlined),
                  title: Text('المظهر'),
                  subtitle: Text('اختيار الوضع الفاتح أو الداكن أو حسب النظام'),
                ),
                RadioListTile<ThemeMode>(
                  value: ThemeMode.system,
                  groupValue: mode,
                  onChanged: (v) {
                    if (v != null)
                      ref.read(themeModeProvider.notifier).setMode(v);
                  },
                  title: const Text('النظام'),
                ),
                RadioListTile<ThemeMode>(
                  value: ThemeMode.light,
                  groupValue: mode,
                  onChanged: (v) {
                    if (v != null)
                      ref.read(themeModeProvider.notifier).setMode(v);
                  },
                  title: const Text('فاتح'),
                ),
                RadioListTile<ThemeMode>(
                  value: ThemeMode.dark,
                  groupValue: mode,
                  onChanged: (v) {
                    if (v != null)
                      ref.read(themeModeProvider.notifier).setMode(v);
                  },
                  title: const Text('داكن'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: Icon(
                auth.isAuthenticated
                    ? Icons.verified_user
                    : Icons.person_outline,
              ),
              title: Text(
                auth.isAuthenticated
                    ? 'الحساب: ' + auth.email!
                    : 'تسجيل الدخول بالحساب',
              ),
              subtitle: Text(
                auth.isAuthenticated
                    ? 'الحساب اختياري • الجلسة محفوظة بأمان على الجهاز'
                    : 'اختياري • لا يمنعك من استخدام التطبيق محلياً',
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => context.push(AppRoutes.auth),
            ),
          ),
          if (auth.isAuthenticated)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                onPressed: auth.loading
                    ? null
                    : () => ref.read(authProvider.notifier).logout(),
                icon: const Icon(Icons.logout),
                label: const Text('تسجيل الخروج'),
              ),
            ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.security_outlined),
              title: const Text('حماية الملفات'),
              subtitle: Text(
                'فحص توقيع PDF وSHA-256 وحدود حجم واسم آمن. الحد الأقصى للـPDF: ' +
                    (SecureFileGuard.maxPdfBytes ~/ (1024 * 1024)).toString() +
                    'MB.',
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => context.push(AppRoutes.security),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.psychology_outlined),
                  title: const Text('الذكاء الاصطناعي المحلي'),
                  subtitle: const Text(
                    'إدارة نموذج GGUF وتشغيل أدوات الذكاء المحلي.',
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.ai),
                ),
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: const Text('مصادر المنهاج'),
                  subtitle: const Text(
                    'استيراد ملفات PDF وربطها بالمواد والدروس.',
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.curriculum),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('النسخ الاحتياطي'),
                  subtitle: const Text(
                    'حفظ واستعادة بيانات الدراسة محلياً بصيغة JSON مع فحص الملف.',
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => _backup(context, ref),
                ),
                ListTile(
                  leading: const Icon(Icons.restore_outlined),
                  title: const Text('استعادة نسخة'),
                  subtitle: const Text(
                    'استبدال بيانات التطبيق من ملف نسخة احتياطية موثوق.',
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => _restore(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.note_alt_outlined),
                  title: const Text('ملاحظاتي'),
                  subtitle: const Text(
                    'حفظ ملاحظات الدراسة محلياً داخل قاعدة البيانات.',
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.notes),
                ),
                ListTile(
                  leading: const Icon(Icons.functions_outlined),
                  title: const Text('القوانين والصيغ'),
                  subtitle: const Text('حفظ القوانين والصيغ المهمة للمواد.'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.formulas),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ref
                .watch(reminderEnabledProvider)
                .when(
                  loading: () => const ListTile(
                    leading: Icon(Icons.notifications_active_outlined),
                    title: Text('تذكير الدراسة اليومي'),
                    subtitle: Text('جاري تحميل إعداد التذكير...'),
                  ),
                  error: (error, _) => ListTile(
                    leading: const Icon(Icons.notifications_active_outlined),
                    title: const Text('تذكير الدراسة اليومي'),
                    subtitle: Text('تعذر تحميل الإعداد: ' + error.toString()),
                  ),
                  data: (enabled) => SwitchListTile(
                    secondary: const Icon(Icons.notifications_active_outlined),
                    title: const Text('تذكير الدراسة اليومي'),
                    subtitle: const Text('إشعار محلي يومياً عند الساعة 19:00.'),
                    value: enabled,
                    onChanged: (value) async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('study_reminders_enabled', value);
                      if (value) {
                        await LocalNotificationService.instance
                            .scheduleDailyStudyReminder();
                      } else {
                        await LocalNotificationService.instance
                            .cancelDailyStudyReminder();
                      }
                      if (context.mounted)
                        ref.invalidate(reminderEnabledProvider);
                    },
                  ),
                ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Bac Pro'),
              subtitle: Text('نظام الدراسة الذكي الشامل'),
            ),
          ),
        ],
      ),
    );
  }
}
