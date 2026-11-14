import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bac_pro/database/app_database.dart';

void main() {
  test('schema v13 upgrades by creating practice attempt storage', () async {
    final executor = NativeDatabase.memory(
      setup: (database) {
        database.execute('PRAGMA user_version = 13');
      },
    );
    final db = AppDatabase(executor);
    addTearDown(db.close);

    final table = await db.customSelect(
      "SELECT name FROM sqlite_master "
      "WHERE type = 'table' AND name = 'practice_attempts'",
    ).getSingleOrNull();
    expect(table?.data['name'], 'practice_attempts');

    final indexes = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'index' "
      "AND name IN ('practice_attempts_lesson_time_idx', "
      "'practice_attempts_question_time_idx')",
    ).get();
    expect(indexes, hasLength(2));
  });
}
