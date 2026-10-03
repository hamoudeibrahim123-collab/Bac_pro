import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/branch_scoped_repositories.dart';

import '../../core/widgets/bac_pro_brand_mark.dart';

class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});
  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  int target = 120;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() {
          target = (p.getInt('daily_study_goal') ?? 120).clamp(1, 1440);
        });
      }
    } catch (_) {
      // Keep the default goal if local preferences are unavailable.
    }
  }

  Future<void> _setTarget() async {
    final c = TextEditingController(text: target.toString());
    final v = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('هدف الدراسة اليومي'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: 'دقيقة'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, int.tryParse(c.text)),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    c.dispose();
    if (v == null || v <= 0) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('daily_study_goal', v.clamp(1, 1440));
      if (mounted) setState(() => target = v.clamp(1, 1440));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('تعذر حفظ الهدف: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final minutes = ref.watch(branchTodayStudyMinutesProvider);
    final progress = (minutes / target).clamp(0, 1).toDouble();
    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.all(8),
          child: BacProBrandMark(size: 40),
        ),
        title: const Text('الأهداف والإنجازات'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Text('هدف الدراسة اليومي'),
                  const SizedBox(height: 10),
                  Text(
                    '${minutes} / ${target} دقيقة',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: progress, minHeight: 10),
                  const SizedBox(height: 12),
                  Text(
                    progress >= 1
                        ? 'تم تحقيق الهدف اليوم 🎉'
                        : 'متبقّي ${target - minutes} دقيقة',
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _setTarget,
                    icon: const Icon(Icons.tune),
                    label: const Text('تعديل الهدف'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.local_fire_department),
              title: const Text('سلسلة الدراسة'),
              subtitle: Text(
                '${ref.watch(branchStudyStreakProvider)} يوم متتالٍ',
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.task_alt),
              title: const Text('إنجاز المهام'),
              subtitle: Text('استخدم المهام اليومية للحفاظ على انتظامك.'),
            ),
          ),
        ],
      ),
    );
  }
}
