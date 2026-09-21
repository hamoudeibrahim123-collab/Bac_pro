import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../pomodoro/application/pomodoro_use_case.dart';

class PomodoroScreen extends ConsumerStatefulWidget {
  const PomodoroScreen({super.key});

  @override
  ConsumerState<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends ConsumerState<PomodoroScreen> {
  static const int focusMinutes = 25;
  static const int breakMinutes = 5;

  Timer? _timer;
  int _seconds = focusMinutes * 60;
  bool _running = false;
  bool _focusMode = true;
  DateTime? _startedAt;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    if (_running) return;

    _startedAt ??= DateTime.now();

    setState(() => _running = true);

    _timer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (_seconds <= 1) {
        _timer?.cancel();

        final started = _startedAt;
        final wasFocus = _focusMode;

        setState(() {
          _running = false;
          _startedAt = null;
          _focusMode = !_focusMode;
          _seconds = (_focusMode ? focusMinutes : breakMinutes) * 60;
        });

        if (wasFocus && started != null) {
          await ref
              .read(pomodoroUseCaseProvider)
              .completeFocusSession(
                startedAt: started,
                endedAt: DateTime.now(),
                durationMinutes: focusMinutes,
              );
        }

        return;
      }

      setState(() => _seconds--);
    });
  }

  void _pause() {
    _timer?.cancel();
    setState(() => _running = false);
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _startedAt = null;
      _focusMode = true;
      _seconds = focusMinutes * 60;
    });
  }

  String get _time {
    final minutes = _seconds ~/ 60;
    final seconds = _seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('جلسة التركيز')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _focusMode ? Icons.psychology : Icons.coffee,
                size: 54,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                _focusMode ? 'وقت التركيز' : 'وقت الاستراحة',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              Text(
                _time,
                style: const TextStyle(
                  fontSize: 72,
                  fontWeight: FontWeight.w300,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 32),
              Wrap(
                spacing: 12,
                children: [
                  FilledButton.icon(
                    onPressed: _running ? _pause : _start,
                    icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                    label: Text(_running ? 'إيقاف مؤقت' : 'ابدأ'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _reset,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('إعادة'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'وقت الاستراحة لا يُحتسب ضمن وقت الدراسة.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
