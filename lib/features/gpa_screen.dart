import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/widgets/bac_pro_brand_mark.dart';
class GPAScreen extends StatefulWidget {
  const GPAScreen({super.key});

  @override
  State<GPAScreen> createState() => _GPAScreenState();
}

class _GPAScreenState extends State<GPAScreen> {
  static const _storageKey = 'gpa_rows_v1';
  final rows = <_RowData>[_RowData()];
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            final restored = decoded
                .whereType<Map>()
                .map(
                  (item) => _RowData.fromMap(Map<String, dynamic>.from(item)),
                )
                .toList();
            if (restored.isNotEmpty) {
              for (final row in rows) {
                row.dispose();
              }
              rows
                ..clear()
                ..addAll(restored);
            }
          }
        } catch (_) {
          await prefs.remove(_storageKey);
        }
      }
    } catch (_) {
      // Keep the calculator usable with its default row.
    }
    if (mounted) setState(() => _loaded = true);
  }


  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(rows.map((row) => row.toMap()).toList()),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ علامات المعدل على الجهاز.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر حفظ بيانات المعدل. حاول مجدداً.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _addRow() {
    setState(() => rows.add(_RowData()));
  }

  void _removeRow(int index) {
    if (rows.length == 1) {
      rows.first.clear();
      setState(() {});
      return;
    }
    final row = rows.removeAt(index);
    row.dispose();
    setState(() {});
  }

  double? _weighted(bool projected) {
    double weighted = 0;
    double coefficients = 0;
    for (final row in rows) {
      final scoreText = projected ? row.expected.text : row.score.text;
      final score = double.tryParse(scoreText.replaceAll(',', '.'));
      final max = double.tryParse(row.max.text.replaceAll(',', '.'));
      final coefficient = double.tryParse(
        row.coefficient.text.replaceAll(',', '.'),
      );
      if (score == null ||
          max == null ||
          max <= 0 ||
          coefficient == null ||
          coefficient <= 0) {
        continue;
      }
      if (score < 0 || score > max) continue;
      weighted += (score / max * 100) * coefficient;
      coefficients += coefficient;
    }
    return coefficients == 0 ? null : weighted / coefficients;
  }

  double? get current => _weighted(false);
  double? get projected => _weighted(true);

  @override
  void dispose() {
    for (final row in rows) {
      row.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentValue = current;
    final projectedValue = projected;
    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.all(8),
          child: BacProBrandMark(size: 40),
        ),
        title: const Text('حاسبة المعدل'),
        actions: [
          IconButton(
            tooltip: 'حفظ',
            onPressed: _loaded && !_saving ? _save : null,
            icon: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'المعدل الحالي يعتمد على العلامات المدخلة. المعدل المتوقع يستخدم خانة التوقعات، والخانات الفارغة لا تدخل بالحساب. تُحفظ البيانات محلياً على الجهاز.',
          ),
          const SizedBox(height: 12),
          ...rows.asMap().entries.map(
            (entry) {
              final index = entry.key;
              final row = entry.value;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: row.name,
                              decoration: const InputDecoration(
                                labelText: 'المادة',
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'حذف المادة',
                            onPressed: () => _removeRow(index),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: row.score,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'علامتي',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: row.expected,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'المتوقعة',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 72,
                            child: TextField(
                              controller: row.max,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'العظمى',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 72,
                            child: TextField(
                              controller: row.coefficient,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'المعامل',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _addRow,
                icon: const Icon(Icons.add),
                label: const Text('مادة'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => setState(() {}),
                child: const Text('احسب'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (currentValue != null)
            Card(
              child: ListTile(
                title: const Text('المعدل الحالي الموزون'),
                subtitle: const Text(
                  'يستبعد المواد التي لا تحتوي علامة حالية أو علامة خارج المجال.',
                ),
                trailing: Text('${currentValue.toStringAsFixed(2)}%'),
              ),
            ),
          if (projectedValue != null)
            Card(
              child: ListTile(
                title: const Text('المعدل المتوقع الموزون'),
                subtitle: const Text(
                  'محاكاة باستخدام العلامات المتوقعة المدخلة.',
                ),
                trailing: Text('${projectedValue.toStringAsFixed(2)}%'),
              ),
            ),
        ],
      ),
    );
  }
}

class _RowData {
  _RowData({
    String name = '',
    String score = '',
    String expected = '',
    String max = '100',
    String coefficient = '1',
  })  : name = TextEditingController(text: name),
        score = TextEditingController(text: score),
        expected = TextEditingController(text: expected),
        max = TextEditingController(text: max),
        coefficient = TextEditingController(text: coefficient);

  factory _RowData.fromMap(Map<String, dynamic> map) => _RowData(
        name: _stringValue(map['name']),
        score: _stringValue(map['score']),
        expected: _stringValue(map['expected']),
        max: _stringValue(map['max'], fallback: '100'),
        coefficient: _stringValue(map['coefficient'], fallback: '1'),
      );

  static String _stringValue(Object? value, {String fallback = ''}) {
    if (value is String) return value;
    if (value is num) return value.toString();
    return fallback;
  }

  final TextEditingController name;
  final TextEditingController score;
  final TextEditingController expected;
  final TextEditingController max;
  final TextEditingController coefficient;

  Map<String, String> toMap() => {
        'name': name.text,
        'score': score.text,
        'expected': expected.text,
        'max': max.text,
        'coefficient': coefficient.text,
      };

  void clear() {
    name.clear();
    score.clear();
    expected.clear();
    max.text = '100';
    coefficient.text = '1';
  }

  void dispose() {
    name.dispose();
    score.dispose();
    expected.dispose();
    max.dispose();
    coefficient.dispose();
  }
}
