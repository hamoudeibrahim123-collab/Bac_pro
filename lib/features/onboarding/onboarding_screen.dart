import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/router/app_router.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _done = 'onboarding_completed';
  static const _branch = 'onboarding_branch';
  static const _goal = 'daily_study_goal';
  static const _exam = 'onboarding_exam_date';
  static const _priority = 'onboarding_priority';
  static const _confidence = 'onboarding_confidence';

  final _pages = PageController();
  int _page = 0;
  int _minutes = 120;
  String? _track;
  String _priorityValue = 'معالجة نقاط الضعف';
  int _confidenceValue = 2;
  DateTime? _examDate;
  bool _saving = false;

  final _tracks = const ['علمي', 'أدبي'];
  final _priorities = const [
    'تثبيت الأساسيات',
    'رفع العلامة',
    'معالجة نقاط الضعف',
    'الاستعداد للامتحان',
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedProfile();
  }

  Future<void> _loadSavedProfile() async {
    try {
      final p = await SharedPreferences.getInstance();
      final completed = p.getBool(_done) ?? false;
      if (completed) {
        if (mounted) context.go(AppRoutes.dashboard);
        return;
      }
      if (!mounted) return;
      setState(() {
        _track = p.getString(_branch);
        _minutes = (p.getInt(_goal) ?? 120).clamp(30, 360);
        final savedPriority = p.getString(_priority);
        _priorityValue = _priorities.contains(savedPriority)
            ? savedPriority!
            : 'معالجة نقاط الضعف';
        _confidenceValue = (p.getInt(_confidence) ?? 2).clamp(1, 4);
        final rawExam = p.getString(_exam);
        _examDate = rawExam == null ? null : DateTime.tryParse(rawExam);
      });
    } catch (_) {
      // Keep safe in-memory defaults if local preferences are temporarily unavailable.
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _selectTrack(String value) async {
    if (!_tracks.contains(value)) return;
    setState(() => _track = value);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_branch, value);
    } catch (error) {
      if (!mounted) return;
      setState(() => _track = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ الفرع الدراسي: $error')),
      );
    }
  }

  Future<void> _finish() async {
    if (_track == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر الفرع العلمي أو الأدبي أولاً')),
      );
      return;
    }

    if (_saving) return;
    setState(() => _saving = true);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_branch, _track!);
      await p.setInt(_goal, _minutes);
      await p.setString(_priority, _priorityValue);
      await p.setInt(_confidence, _confidenceValue);
      if (_examDate == null) {
        await p.remove(_exam);
      } else {
        await p.setString(_exam, _examDate!.toIso8601String());
      }
      // Mark completion last so a partial save never looks like a completed profile.
      await p.setBool(_done, true);
      if (mounted) {
        setState(() => _saving = false);
        context.go(AppRoutes.dashboard);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ ملف الدراسة: $error')),
      );
    }
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final firstDate = DateTime(today.year, today.month, today.day);
    final lastDate = firstDate.add(const Duration(days: 1000));
    final savedDate = _examDate;
    final initialDate = savedDate == null || savedDate.isBefore(firstDate)
        ? firstDate.add(const Duration(days: 180))
        : savedDate.isAfter(lastDate)
            ? lastDate
            : savedDate;
    final d = await showDatePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDate: initialDate,
      helpText: 'متى موعد امتحانك؟',
    );
    if (d != null) setState(() => _examDate = d);
  }

  Widget _choice(
    String title,
    String value,
    String? selected,
    ValueChanged<String> onTap,
  ) {
    final active = value == selected;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onTap(value),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.outlineVariant,
              width: active ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                active
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(int page) {
    if (page == 0) {
      return ListView(
        padding: EdgeInsets.zero,
        children: [
          Icon(Icons.auto_awesome, size: 54),
          SizedBox(height: 24),
          Text(
            'خلّينا نبني خطة تناسبك',
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 14),
          Text(
            'Bac Pro سيستخدم إجاباتك كبداية فقط، ثم يعدّل الخطة لاحقاً حسب أخطائك ومراجعاتك ونتائجك.',
            style: TextStyle(fontSize: 17, height: 1.5),
          ),
          SizedBox(height: 24),
          _Info(
            icon: Icons.school_outlined,
            text: 'أول شيء سنحدّد فرعك: علمي أو أدبي، حتى لا نعطيك أسئلة ومواد من فرع آخر.',
          ),
          _Info(
            icon: Icons.timer_outlined,
            text: 'نحدد وقت الدراسة اليومي الواقعي.',
          ),
          _Info(
            icon: Icons.track_changes_outlined,
            text: 'نختار هدفك الأول لتبدأ بخطوات واضحة.',
          ),
        ],
      );
    }
    if (page == 1) {
      return ListView(
        children: [
          const Text(
            'ملف الدراسة',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          const Text('ما هو فرعك الدراسي؟'),
          const SizedBox(height: 10),
          ..._tracks.map(
            (x) => _choice(
              x,
              x,
              _track,
              _selectTrack,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'هذا الاختيار أساسي: سنستخدمه لتصفية المواد والأسئلة والاختبارات.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          const Text('كم تستطيع أن تدرس يومياً بشكل واقعي؟'),
          Text(
            '$_minutes دقيقة يومياً',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Slider(
            min: 30,
            max: 360,
            divisions: 11,
            value: _minutes.toDouble(),
            onChanged: (v) => setState(() => _minutes = v.round()),
          ),
        ],
      );
    }
    if (page == 2) {
      final label = _examDate == null
          ? 'لم أحدد الموعد بعد'
          : '${_examDate!.day}/${_examDate!.month}/${_examDate!.year}';
      return ListView(
        children: [
          const Text(
            'موعد الامتحان',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          const Text(
            'إذا كان الموعد معروفاً، سيستخدمه النظام لحساب ضغط الامتحان وترتيب الخطة.',
          ),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: const Icon(Icons.event_outlined),
              title: Text(label),
              subtitle: const Text('يمكنك تغييره لاحقاً'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickDate,
            ),
          ),
          if (_examDate != null)
            TextButton.icon(
              onPressed: () => setState(() => _examDate = null),
              icon: const Icon(Icons.clear),
              label: const Text('إزالة الموعد'),
            ),
        ],
      );
    }
    return ListView(
      children: [
        const Text(
          'ما الذي يهمك الآن؟',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        const Text(
          'هذا يحدد نقطة البداية فقط، وليس حكماً نهائياً على مستواك.',
        ),
        const SizedBox(height: 18),
        ..._priorities.map(
          (x) => _choice(
            x,
            x,
            _priorityValue,
            (v) => setState(() => _priorityValue = v),
          ),
        ),
        const SizedBox(height: 14),
        const Text('كيف تقيّم ثقتك الحالية؟'),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 1, label: Text('ضعيفة')),
            ButtonSegment(value: 2, label: Text('متوسطة')),
            ButtonSegment(value: 3, label: Text('جيدة')),
            ButtonSegment(value: 4, label: Text('قوية')),
          ],
          selected: {_confidenceValue},
          onSelectionChanged: (v) =>
              setState(() => _confidenceValue = v.first),
        ),
      ],
    );
  }

  void _next() {
    if (_page == 1 && _track == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر الفرع العلمي أو الأدبي للمتابعة')),
      );
      return;
    }
    if (_page == 3) {
      _finish();
      return;
    }
    _pages.nextPage(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Row(
                    children: [
                      Text(
                        'Bac Pro',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const Spacer(),
                      Text('${_page + 1}/4'),
                    ],
                  ),
                ),
                LinearProgressIndicator(value: (_page + 1) / 4),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final horizontalPadding =
                          constraints.maxWidth < 360 ? 16.0 : 20.0;
                      final topPadding =
                          constraints.maxHeight < 560 ? 16.0 : 28.0;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 84),
                        child: PageView.builder(
                          controller: _pages,
                          physics: const NeverScrollableScrollPhysics(),
                          onPageChanged: (v) => setState(() => _page = v),
                          itemCount: 4,
                          itemBuilder: (context, index) {
                            return Padding(
                              padding: EdgeInsets.fromLTRB(
                                horizontalPadding,
                                topPadding,
                                horizontalPadding,
                                8,
                              ),
                              child: _content(index),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Row(
                children: [
                  if (_page > 0)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(88, 46),
                      ),
                      onPressed: _saving
                          ? null
                          : () => _pages.previousPage(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOut,
                              ),
                      child: const Text('رجوع'),
                    ),
                  if (_page > 0) const SizedBox(width: 12),
                  Expanded(
                    child: _OnboardingActionButton(
                      key: const ValueKey('onboarding-next-action'),
                      label: _page == 3 ? 'ابدأ الدراسة' : 'التالي',
                      enabled: !_saving,
                      loading: _saving,
                      onPressed: _next,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingActionButton extends StatelessWidget {
  const _OnboardingActionButton({
    super.key,
    required this.label,
    required this.enabled,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final bool enabled;
  final bool loading;
  final VoidCallback onPressed;

  static const _darkActionColor = Color(0xFFB8C1FF);
  static const _darkActionTextColor = Color(0xFF111425);
  static const _lightActionColor = Color(0xFF3157D5);
  static const _lightActionTextColor = Colors.white;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor =
        isDark ? _darkActionColor : _lightActionColor;
    final foregroundColor =
        isDark ? _darkActionTextColor : _lightActionTextColor;
    final disabledBackground =
        isDark ? const Color(0xFF2A2F3A) : const Color(0xFFE3E6EE);
    final disabledForeground =
        isDark ? const Color(0xFF8D94A3) : const Color(0xFF727887);

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: enabled ? backgroundColor : disabledBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? onPressed : null,
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 52,
              width: double.infinity,
              child: Center(
                child: loading
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: foregroundColor,
                        ),
                      )
                    : Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: enabled
                              ? foregroundColor
                              : disabledForeground,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      );
}
