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
      'الانكليزية',
      'الانجليزي',
      'اللغة الانكليزية',
      'اللغة الانجليزية',
      'فرنسي',
      'الفرنسية',
      'اللغة الفرنسية',
      'روسي',
      'الروسية',
      'اللغة الروسية',
      'التربية الدينية',
      'التربية الاسلامية',
      'التربية الوطنية',
      'التربية المسيحية',
    ];

    if (common.any((value) => name.contains(_normalize(value)))) {
      return true;
    }

    const scientificOnly = [
      'رياضيات',
      'الرياضيات',
      'فيزياء',
      'الفيزياء',
      'كيمياء',
      'الكيمياء',
      'علم الاحياء',
      'علم الأحياء',
      'احياء',
      'أحياء',
    ];
    const literaryOnly = [
      'تاريخ',
      'التاريخ',
      'جغرافيا',
      'الجغرافيا',
      'جغرافية',
      'الجغرافية',
      'فلسفة',
      'الفلسفة',
    ];

    if (branch == scientific) {
      if (scientificOnly.any((value) => name.contains(_normalize(value)))) {
        return true;
      }
      if (literaryOnly.any((value) => name.contains(_normalize(value)))) {
        return false;
      }
    }

    if (branch == literary) {
      if (literaryOnly.any((value) => name.contains(_normalize(value)))) {
        return true;
      }
      if (scientificOnly.any((value) => name.contains(_normalize(value)))) {
        return false;
      }
    }

    // Unknown names are user-created/custom subjects. Keep them visible in
    // every branch rather than silently deleting them from the student's view.
    return true;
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
