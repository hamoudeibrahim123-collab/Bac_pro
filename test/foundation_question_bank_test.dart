import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bac_pro/core/services/branch_subject_filter.dart';
import 'package:bac_pro/core/services/foundation_question_bank_service.dart';
import 'package:bac_pro/database/app_database.dart';

void main() {
  test('foundation bank fills a branch subject to the assessment minimum', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final subjectId = await db.into(db.subjects).insert(
      SubjectsCompanion.insert(name: 'رياضيات'),
    );

    final seeded = await const FoundationQuestionBankService()
        .ensureForBranch(db, BranchSubjectFilter.scientific);

    final questions = await (db.select(db.questions)
          ..where((q) => q.subjectId.equals(subjectId)))
        .get();

    expect(seeded, contains(subjectId));
    expect(
      questions.length,
      greaterThanOrEqualTo(FoundationQuestionBankService.minimumQuestions),
    );
  });

  test('foundation bank does not seed a subject outside the selected branch', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final subjectId = await db.into(db.subjects).insert(
      SubjectsCompanion.insert(name: 'التاريخ'),
    );

    final seeded = await const FoundationQuestionBankService()
        .ensureForBranch(db, BranchSubjectFilter.scientific);

    final questions = await (db.select(db.questions)
          ..where((q) => q.subjectId.equals(subjectId)))
        .get();

    expect(seeded, isNot(contains(subjectId)));
    expect(questions, isEmpty);
  });
}
