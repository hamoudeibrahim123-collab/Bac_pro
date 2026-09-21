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
    return db
        .into(db.subjects)
        .insert(
          SubjectsCompanion.insert(
            name: name,
            colorHex: Value(colorHex),
            icon: Value(icon),
            coefficient: Value(coefficient),
            targetMastery: Value(targetMastery),
          ),
        );
  }
}
