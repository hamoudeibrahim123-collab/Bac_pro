import 'package:flutter_test/flutter_test.dart';

import 'package:bac_pro/core/services/branch_subject_filter.dart';

void main() {
  test('keeps custom subjects visible in either branch', () {
    expect(
      BranchSubjectFilter.matches(
        branch: BranchSubjectFilter.scientific,
        subjectName: 'مادة اختيارية',
      ),
      isTrue,
    );
    expect(
      BranchSubjectFilter.matches(
        branch: BranchSubjectFilter.literary,
        subjectName: 'مادة اختيارية',
      ),
      isTrue,
    );
  });


  test('scientific branch includes scientific subjects', () {
    expect(
      BranchSubjectFilter.matches(
        branch: BranchSubjectFilter.scientific,
        subjectName: 'الرياضيات',
      ),
      isTrue,
    );
    expect(
      BranchSubjectFilter.matches(
        branch: BranchSubjectFilter.scientific,
        subjectName: 'الفيزياء',
      ),
      isTrue,
    );
    expect(
      BranchSubjectFilter.matches(
        branch: BranchSubjectFilter.scientific,
        subjectName: 'التاريخ',
      ),
      isFalse,
    );
  });

  test('literary branch includes literary subjects', () {
    expect(
      BranchSubjectFilter.matches(
        branch: BranchSubjectFilter.literary,
        subjectName: 'التاريخ',
      ),
      isTrue,
    );
    expect(
      BranchSubjectFilter.matches(
        branch: BranchSubjectFilter.literary,
        subjectName: 'الفلسفة',
      ),
      isTrue,
    );
    expect(
      BranchSubjectFilter.matches(
        branch: BranchSubjectFilter.literary,
        subjectName: 'الكيمياء',
      ),
      isFalse,
    );
  });

  test('common subjects are available to both branches', () {
    expect(
      BranchSubjectFilter.matches(
        branch: BranchSubjectFilter.scientific,
        subjectName: 'اللغة العربية',
      ),
      isTrue,
    );
    expect(
      BranchSubjectFilter.matches(
        branch: BranchSubjectFilter.literary,
        subjectName: 'اللغة الإنكليزية',
      ),
      isTrue,
    );
  });
}
