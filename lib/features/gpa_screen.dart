import 'package:flutter/material.dart';

class GPAScreen extends StatefulWidget {
  const GPAScreen({super.key});

  @override
  State<GPAScreen> createState() => _GPAScreenState();
}

class _GPAScreenState extends State<GPAScreen> {
  final rows = <_RowData>[_RowData()];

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
      appBar: AppBar(title: const Text('حاسبة المعدل')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'المعدل الحالي يعتمد على العلامات المدخلة. المعدل المتوقع يستخدم خانة التوقعات، والخانات الفارغة لا تدخل بالحساب.',
          ),
          const SizedBox(height: 12),
          ...rows.map(
            (row) => Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    TextField(
                      controller: row.name,
                      decoration: const InputDecoration(labelText: 'المادة'),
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
            ),
          ),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => setState(() => rows.add(_RowData())),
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
                  'يستبعد المواد التي لا تحتوي علامة حالية.',
                ),
                trailing: Text(currentValue.toStringAsFixed(2) + '%'),
              ),
            ),
          if (projectedValue != null)
            Card(
              child: ListTile(
                title: const Text('المعدل المتوقع الموزون'),
                subtitle: const Text(
                  'محاكاة باستخدام العلامات المتوقعة المدخلة.',
                ),
                trailing: Text(projectedValue.toStringAsFixed(2) + '%'),
              ),
            ),
        ],
      ),
    );
  }
}

class _RowData {
  final name = TextEditingController();
  final score = TextEditingController();
  final expected = TextEditingController();
  final max = TextEditingController(text: '100');
  final coefficient = TextEditingController(text: '1');

  void dispose() {
    name.dispose();
    score.dispose();
    expected.dispose();
    max.dispose();
    coefficient.dispose();
  }
}
