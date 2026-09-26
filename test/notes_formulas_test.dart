import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/features/notes/notes_repository.dart';
import 'package:bac_pro/features/formulas/formulas_repository.dart';

void main() {
  test('notes persist, update and delete', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = NotesRepository(db);
    final id = await repo.save(title: 'ملخص', content: 'نص مهم');
    var rows = await db.select(db.notes).get();
    expect(rows.single.title, 'ملخص');
    await repo.save(id: id, title: 'ملخص محدث', content: 'نص جديد');
    rows = await db.select(db.notes).get();
    expect(rows.single.content, 'نص جديد');
    await repo.delete(id);
    expect(await db.select(db.notes).get(), isEmpty);
  });

  test('formulas persist and reject empty required fields', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = FormulasRepository(db);
    final id = await repo.save(
      name: 'قانون السرعة',
      expression: 'v = d / t',
      description: 'المسافة على الزمن',
    );
    final row = (await db.select(db.formulas).getSingle());
    expect(row.id, id);
    expect(row.expression, 'v = d / t');
    await expectLater(
      () => repo.save(name: '', expression: 'x'),
      throwsArgumentError,
    );
  });
}
