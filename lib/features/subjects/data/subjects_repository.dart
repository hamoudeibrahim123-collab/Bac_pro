import 'package:drift/drift.dart';

import '../../../database/app_database.dart';

class SubjectsRepository {
  final AppDatabase db;

  const SubjectsRepository(this.db);

  Stream<List<Subject>> watchAll() {
    return (db.select(
      db.subjects,
    )..orderBy([(table) => OrderingTerm(expression: table.name)])).watch();
  }

  Future<int> addSubject({
    required String name,
    String colorHex = '#3157D5',
    String? icon,
    int coefficient = 1,
    int targetMastery = 80,
  }) {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError('اسم المادة مطلوب.');
    }
    final safeCoefficient = coefficient.clamp(1, 20);
    final safeTargetMastery = targetMastery.clamp(0, 100);
    return db
        .into(db.subjects)
        .insert(
          SubjectsCompanion.insert(
            name: normalizedName,
            colorHex: Value(colorHex.trim().isEmpty ? '#3157D5' : colorHex.trim()),
            icon: Value(icon),
            coefficient: Value(safeCoefficient),
            targetMastery: Value(safeTargetMastery),
          ),
        );
  }
}
