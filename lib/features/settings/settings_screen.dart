import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
                  subtitle: Text('الوضع الحالي يتبع إعدادات النظام'),
                ),
                SwitchListTile(
                  value: Theme.of(context).brightness == Brightness.dark,
                  onChanged: null,
                  title: const Text('الوضع الداكن'),
                  subtitle: const Text('سنضيف التحكم اليدوي لاحقًا'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.notifications_outlined),
                  title: Text('الإشعارات'),
                  subtitle: Text('مراجعات، دراسة، امتحانات، streak'),
                  trailing: Icon(Icons.chevron_left),
                ),
                ListTile(
                  leading: Icon(Icons.backup_outlined),
                  title: Text('النسخ الاحتياطي'),
                  subtitle: Text('Backup / Restore لبياناتك'),
                  trailing: Icon(Icons.chevron_left),
                ),
                ListTile(
                  leading: Icon(Icons.psychology_outlined),
                  title: Text('الذكاء الاصطناعي المحلي'),
                  subtitle: Text(
                    'طبقة الذكاء المحلي مفعّلة، ويمكن ربط نموذج الجهاز لاحقًا',
                  ),
                  trailing: Icon(Icons.chevron_left),
                ),
              ],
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
