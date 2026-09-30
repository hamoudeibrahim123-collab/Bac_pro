class BranchSubjectFilter {
  static const scientific = 'علمي';
  static const literary = 'أدبي';

  static bool matches({
    required String branch,
    required String subjectName,
  }) {
    final name = _normalize(subjectName);

    const common = [
      'العربية',
      'اللغة العربية',
      'انكليزي',
      'الانكليزي',
      'الإنكليزي',
      'اللغة الانكليزية',
      'اللغة الإنكليزية',
      'فرنسي',
      'الفرنسية',
      'اللغة الفرنسية',
      'التربية الدينية',
      'التربية الاسلامية',
      'التربية الإسلامية',
      'التربية الوطنية',
    ];

    if (common.any((value) => name.contains(_normalize(value)))) {
      return true;
    }

    if (branch == scientific) {
      const scientificOnly = [
        'رياضيات',
        'الرياضيات',
        'فيزياء',
        'الفيزياء',
        'كيمياء',
        'الكيمياء',
        'علم الاحياء',
        'علم الأحياء',
        'أحياء',
        'احياء',
      ];
      return scientificOnly.any(
        (value) => name.contains(_normalize(value)),
      );
    }

    if (branch == literary) {
      const literaryOnly = [
        'تاريخ',
        'التاريخ',
        'جغرافيا',
        'الجغرافيا',
        'فلسفة',
        'الفلسفة',
      ];
      return literaryOnly.any(
        (value) => name.contains(_normalize(value)),
      );
    }

    return false;
  }

  static String _normalize(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي');
  }
}
