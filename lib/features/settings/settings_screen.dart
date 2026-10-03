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
import '../../core/services/branch_subject_filter.dart';
import '../../core/services/branch_scoped_repositories.dart';
import '../../core/services/student_branch_context.dart';
import '../../core/widgets/bac_pro_brand_mark.dart';

import 'package:shared_preferences/shared_preferences.dart';

final studyReminderEnabledProvider = FutureProvider<bool>((ref) async {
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

  Future<void> _changeBranch(BuildContext context, WidgetRef ref) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getString('onboarding_branch');
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تغيير الفرع'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'سيعاد بناء خطة الدراسة وفق الفرع الجديد، وستعاد اختبارات تحديد المستوى.',
            ),
            const SizedBox(height: 12),
            RadioListTile<String>(
              value: BranchSubjectFilter.scientific,
              groupValue: current,
              title: const Text('علمي'),
              onChanged: (v) => Navigator.pop(dialogContext, v),
            ),
            RadioListTile<String>(
              value: BranchSubjectFilter.literary,
              groupValue: current,
              title: const Text('أدبي'),
              onChanged: (v) => Navigator.pop(dialogContext, v),
            ),
          ],
        ),
      ),
    );
    if (selected == null || selected == current) return;
    await prefs.setString('onboarding_branch', selected);
    // Keep each branch's history isolated and recoverable. Switching branches
    // must not delete prior assessment results or study history.
    await prefs.remove('plan_completed_items');
    await prefs.remove('plan_day');
    ref.invalidate(studentBranchProvider);
    ref.invalidate(branchSubjectsProvider);
    ref.invalidate(branchLessonsProvider);
    ref.invalidate(branchTasksProvider);
    ref.invalidate(branchQuestionsProvider);
    ref.invalidate(branchExamPapersProvider);
    ref.invalidate(branchMistakesProvider);
    ref.invalidate(branchReviewsProvider);
    ref.invalidate(branchStudySessionsProvider);
    ref.invalidate(branchExamAttemptsProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم تغيير الفرع إلى $selected وإعادة ضبط خطة الفرع.'),
        ),
      );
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
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).colorScheme.primary,
                  const Color(0xFF145277),
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Row(
              children: [
                BacProBrandMark(size: 58),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BAC PRO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'اضبط تجربتك الدراسية كما تناسبك',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.school_outlined),
              title: const Text('الفرع الدراسي'),
              subtitle: const Text(
                'تغيير بين العلمي والأدبي يعيد بناء الخطة واختبارات المستوى.',
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => _changeBranch(context, ref),
            ),
          ),
          const SizedBox(height: 12),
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
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.style_outlined),
                  title: const Text('أدوات الدراسة'),
                  subtitle: const Text(
                    'البطاقات، الأسئلة، الامتحان الذكي، وتقرير التعلم.',
                  ),
                  trailing: const Icon(Icons.chevron_left),
                ),
                ListTile(
                  leading: const Icon(Icons.style_outlined),
                  title: const Text('البطاقات الذكية'),
                  subtitle: const Text('راجع البطاقات المستحقة للفرع الحالي.'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.flashcards),
                ),
                ListTile(
                  leading: const Icon(Icons.quiz_outlined),
                  title: const Text('بنك الأسئلة'),
                  subtitle: const Text('حل الأسئلة وسجل الأخطاء لتحسين الخطة.'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.questions),
                ),
                ListTile(
                  leading: const Icon(Icons.timer_outlined),
                  title: const Text('الامتحان الذكي'),
                  subtitle: const Text('محاكاة تكيفية من بنك الأسئلة المحلي.'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.smartExam),
                ),
                ListTile(
                  leading: const Icon(Icons.assessment_outlined),
                  title: const Text('تقرير التعلم'),
                  subtitle: const Text(
                    'ملخص نقاط القوة والضعف والخطوة التالية.',
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.learningReport),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: const Text('الأهداف والإنجازات'),
                  subtitle: const Text('تابع هدف الدراسة اليومي والسلسلة.'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.goals),
                ),
                ListTile(
                  leading: const Icon(Icons.calculate_outlined),
                  title: const Text('حاسبة المعدل'),
                  subtitle: const Text(
                    'احسب المعدل الحالي والمتوقع بالمعاملات.',
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.gpa),
                ),
                ListTile(
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: const Text('التقويم الدراسي'),
                  subtitle: const Text('راجع جلسات الدراسة والمهام حسب اليوم.'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.calendar),
                ),
                ListTile(
                  leading: const Icon(Icons.emoji_events_outlined),
                  title: const Text('الإنجازات والشارات'),
                  subtitle: const Text('النقاط، المستوى، السلسلة والشارات.'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.gamification),
                ),
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: const Text('الأمان'),
                  subtitle: const Text('فحص الملفات وإعدادات الحماية.'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.push(AppRoutes.security),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ref
                .watch(studyReminderEnabledProvider)
                .when(
                  loading: () => const ListTile(
                    leading: Icon(Icons.notifications_active_outlined),
                    title: Text('تذكير الدراسة اليومي'),
                    subtitle: Text('جاري تحميل إعداد التذكير…'),
                  ),
                  error: (_, __) => SwitchListTile(
                    secondary: const Icon(Icons.notifications_active_outlined),
                    title: const Text('تذكير الدراسة اليومي'),
                    subtitle: const Text('تعذر تحميل إعداد التذكير.'),
                    value: false,
                    onChanged: null,
                  ),
                  data: (enabled) => SwitchListTile(
                    secondary: const Icon(Icons.notifications_active_outlined),
                    title: const Text('تذكير الدراسة اليومي'),
                    subtitle: const Text('إشعار محلي يومياً عند الساعة 19:00.'),
                    value: enabled,
                    onChanged: (value) async {
                      try {
                        final prefs = await SharedPreferences.getInstance();
                        if (value) {
                          await LocalNotificationService.instance
                              .scheduleDailyStudyReminder();
                        } else {
                          await LocalNotificationService.instance
                              .cancelDailyStudyReminder();
                        }
                        await prefs.setBool('study_reminders_enabled', value);
                        ref.invalidate(studyReminderEnabledProvider);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                value
                                    ? 'تم تفعيل تذكير الدراسة.'
                                    : 'تم إيقاف تذكير الدراسة.',
                              ),
                            ),
                          );
                        }
                      } catch (error) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('تعذر تغيير التذكير: $error'),
                            ),
                          );
                        }
                      }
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
