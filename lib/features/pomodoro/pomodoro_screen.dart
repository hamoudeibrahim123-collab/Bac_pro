import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../core/services/branch_scoped_repositories.dart';
import '../pomodoro/application/pomodoro_use_case.dart';

class PomodoroScreen extends ConsumerStatefulWidget {
  const PomodoroScreen({super.key});
  @override
  ConsumerState<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends ConsumerState<PomodoroScreen> {
  int _focusMinutes = 25;
  int _breakMinutes = 5;
  int _seconds = 1500;
  bool _running = false;
  bool _focusMode = true;
  DateTime? _startedAt;
  DateTime? _runStartedAt;
  int _focusedElapsedSeconds = 0;
  int? _subjectId;
  int? _lessonId;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _focusMode = true;
      _startedAt = null;
      _runStartedAt = null;
      _focusedElapsedSeconds = 0;
      _seconds = _focusMinutes * 60;
    });
  }

  void _start() {
    if (_running) return;
    _startedAt ??= DateTime.now();
    _runStartedAt = DateTime.now();
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (_seconds > 1) {
        setState(() => _seconds--);
        return;
      }
      _timer?.cancel();
      final started = _startedAt;
      final wasFocus = _focusMode;
      if (wasFocus && _runStartedAt != null) {
        _focusedElapsedSeconds += DateTime.now().difference(_runStartedAt!).inSeconds;
      }
      _runStartedAt = null;
      setState(() {
        _running = false;
        _startedAt = null;
        _focusMode = !_focusMode;
        _seconds = (_focusMode ? _focusMinutes : _breakMinutes) * 60;
      });
      var focusSaved = true;
      if (wasFocus && started != null) {
        try {
          await ref
              .read(pomodoroUseCaseProvider)
              .completeFocusSession(
                subjectId: _subjectId,
                lessonId: _lessonId,
                startedAt: started,
                endedAt: DateTime.now(),
                durationMinutes: (_focusedElapsedSeconds / 60)
                    .round()
                    .clamp(1, _focusMinutes)
                    .toInt(),
              );
          _focusedElapsedSeconds = 0;
        } catch (error) {
          focusSaved = false;
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('تعذر تسجيل جلسة التركيز: $error')),
            );
          }
        }
      }
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              wasFocus
                  ? (focusSaved
                      ? 'انتهت جلسة التركيز وسُجلت في الإحصائيات.'
                      : 'انتهت جلسة التركيز، لكن تعذر تسجيلها.')
                  : 'انتهت الاستراحة.',
            ),
          ),
        );
    });
  }

  void _pause() {
    _timer?.cancel();
    if (_focusMode && _runStartedAt != null) {
      _focusedElapsedSeconds += DateTime.now().difference(_runStartedAt!).inSeconds;
    }
    _runStartedAt = null;
    setState(() => _running = false);
  }

  void _applyDurations(int focus, int rest) {
    if (_running) return;
    setState(() {
      _focusMinutes = focus;
      _breakMinutes = rest;
      _seconds = (_focusMode ? focus : rest) * 60;
    });
  }

  String get _time {
    final m = _seconds ~/ 60;
    final s = _seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(branchSubjectsProvider).value ?? const <Subject>[];
    final allLessons = ref.watch(branchLessonsProvider).value ?? const <Lesson>[];
    final lessons = _subjectId == null
        ? const <Lesson>[]
        : allLessons.where((lesson) => lesson.subjectId == _subjectId).toList();
    final todayMinutes = ref.watch(branchTodayStudyMinutesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('جلسة التركيز')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.insights),
              title: const Text('دراسة اليوم'),
              subtitle: Text('$todayMinutes دقيقة تركيز مسجلة'),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _subjectId,
            decoration: const InputDecoration(labelText: 'المادة (اختياري)'),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('بدون مادة'),
              ),
              ...subjects.map(
                (s) => DropdownMenuItem<int?>(value: s.id, child: Text(s.name)),
              ),
            ],
            onChanged: _running
                ? null
                : (v) => setState(() {
                      _subjectId = v;
                      _lessonId = null;
                    }),
          ),
          if (_subjectId != null) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              initialValue: _lessonId,
              decoration: const InputDecoration(labelText: 'الدرس (اختياري)'),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('بدون درس محدد'),
                ),
                ...lessons.map(
                  (lesson) => DropdownMenuItem<int?>(
                    value: lesson.id,
                    child: Text(lesson.title),
                  ),
                ),
              ],
              onChanged:
                  _running ? null : (v) => setState(() => _lessonId = v),
            ),
          ],
          const SizedBox(height: 24),
          Center(
            child: Icon(
              _focusMode ? Icons.psychology : Icons.coffee,
              size: 54,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              _focusMode ? 'وقت التركيز' : 'وقت الاستراحة',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              _time,
              style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w300),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: _running ? _pause : _start,
                icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                label: Text(_running ? 'إيقاف مؤقت' : 'ابدأ'),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _reset,
                icon: const Icon(Icons.restart_alt),
                label: const Text('إعادة'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'المدة',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('25 / 5'),
                        selected: _focusMinutes == 25 && _breakMinutes == 5,
                        onSelected: (_) => _applyDurations(25, 5),
                      ),
                      ChoiceChip(
                        label: const Text('50 / 10'),
                        selected: _focusMinutes == 50 && _breakMinutes == 10,
                        onSelected: (_) => _applyDurations(50, 10),
                      ),
                      ChoiceChip(
                        label: const Text('90 / 15'),
                        selected: _focusMinutes == 90 && _breakMinutes == 15,
                        onSelected: (_) => _applyDurations(90, 15),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _running
                        ? null
                        : () async {
                            final focus = await _askMinutes(
                              'مدة التركيز',
                              _focusMinutes,
                            );
                            if (focus == null) return;
                            final rest = await _askMinutes(
                              'مدة الاستراحة',
                              _breakMinutes,
                            );
                            if (rest != null) _applyDurations(focus, rest);
                          },
                    icon: const Icon(Icons.tune),
                    label: const Text('مدة مخصصة'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              'الاستراحة لا تُحتسب ضمن وقت الدراسة. لا تُسجل جلسة التركيز إلا عند اكتمالها.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Future<int?> _askMinutes(String title, int initial) async {
    final c = TextEditingController(text: initial.toString());
    final value = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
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
            onPressed: () {
              final n = int.tryParse(c.text);
              if (n != null && n > 0 && n <= 180) Navigator.pop(context, n);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    c.dispose();
    return value;
  }
}
