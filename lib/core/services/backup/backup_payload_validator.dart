/// Checks backup structure and relational integrity before any restore mutation.
class BackupPayloadValidator {
  const BackupPayloadValidator._();

  static const _requiredTables = [
    'subjects', 'lessons', 'tasks', 'flashcards', 'questions', 'mistakes',
    'reviews', 'studySessions', 'curriculumDocuments', 'curriculumChunks',
    'examPapers', 'examQuestions',
  ];
  static const _optionalTables = [
    'notes', 'formulas', 'examAttempts', 'examAttemptAnswers', 'practiceAttempts',
  ];

  static const _requiredInts = <String, List<String>>{
    'subjects': ['coefficient', 'targetMastery'],
    'lessons': ['subjectId', 'mastery', 'estimatedMinutes'],
    'tasks': ['priority', 'estimatedMinutes'],
    'flashcards': ['difficulty', 'repetitions'],
    'questions': ['difficulty'],
    'mistakes': ['repetitions', 'mastery'],
    'reviews': ['intervalDays'],
    'studySessions': ['durationMinutes'],
    'curriculumDocuments': ['pageCount'],
    'curriculumChunks': ['documentId', 'pageNumber', 'chunkIndex', 'tokenEstimate'],
    'examPapers': ['year'],
    'examQuestions': ['paperId', 'questionNumber', 'difficulty'],
    'examAttempts': ['totalQuestions', 'answeredQuestions', 'correctQuestions', 'durationSeconds'],
    'examAttemptAnswers': ['attemptId', 'questionId'],
    'practiceAttempts': ['questionId', 'responseTimeSeconds', 'difficulty', 'hintsUsed'],
  };
  static const _nullableInts = <String, List<String>>{
    'tasks': ['subjectId', 'lessonId'],
    'notes': ['subjectId', 'lessonId'],
    'formulas': ['subjectId', 'lessonId'],
    'flashcards': ['subjectId', 'lessonId'],
    'questions': ['subjectId', 'lessonId'],
    'mistakes': ['questionId', 'subjectId', 'lessonId'],
    'reviews': ['flashcardId', 'mistakeId', 'quality'],
    'studySessions': ['subjectId', 'lessonId'],
    'curriculumDocuments': ['subjectId', 'lessonId'],
    'curriculumChunks': ['subjectId', 'lessonId'],
    'examPapers': ['subjectId', 'questionDocumentId', 'solutionDocumentId', 'markingRubricDocumentId', 'durationMinutes'],
    'examQuestions': ['sourceQuestionId', 'mark', 'lessonId'],
    'examAttempts': ['paperId'],
    'practiceAttempts': ['subjectId', 'lessonId', 'confidence'],
  };
  static const _requiredStrings = <String, List<String>>{
    'subjects': ['name', 'colorHex', 'createdAt', 'updatedAt'],
    'lessons': ['title', 'createdAt', 'updatedAt'],
    'tasks': ['title', 'createdAt', 'updatedAt'],
    'notes': ['title', 'content', 'createdAt', 'updatedAt'],
    'formulas': ['name', 'expression', 'createdAt', 'updatedAt'],
    'flashcards': ['front', 'back', 'tags', 'createdAt'],
    'questions': ['question', 'answer', 'createdAt'],
    'mistakes': ['category', 'createdAt', 'updatedAt'],
    'reviews': ['scheduledAt', 'createdAt'],
    'studySessions': ['startedAt', 'sessionType', 'createdAt'],
    'curriculumDocuments': ['title', 'fileName', 'localPath', 'sourceType', 'sha256', 'status', 'createdAt', 'updatedAt'],
    'curriculumChunks': ['content', 'normalizedText', 'createdAt'],
    'examPapers': ['branch', 'session', 'examType', 'title', 'createdAt'],
    'examQuestions': ['content', 'createdAt'],
    'examAttempts': ['title', 'startedAt'],
    'examAttemptAnswers': ['answeredAt'],
    'practiceAttempts': ['source', 'occurredAt'],
  };
  static const _nullableStrings = <String, List<String>>{
    'subjects': ['icon'],
    'lessons': ['description'],
    'tasks': ['description'],
    'questions': ['optionsJson', 'explanation', 'source'],
    'mistakes': ['note'],
    'curriculumDocuments': ['errorMessage'],
    'examPapers': ['sourceUrl'],
    'examQuestions': ['answer', 'rubric'],
    'practiceAttempts': ['conceptTag', 'responseText', 'errorCategory'],
  };
  static const _requiredBools = <String, List<String>>{
    'tasks': ['completed'],
    'studySessions': ['isFocusSession'],
    'examAttemptAnswers': ['correct'],
    'practiceAttempts': ['isCorrect'],
  };
  static const _nullableDates = <String, List<String>>{
    'tasks': ['dueDate', 'completedAt'],
    'flashcards': ['nextReviewAt', 'lastReviewedAt'],
    'mistakes': ['nextReviewAt'],
    'reviews': ['completedAt'],
    'studySessions': ['endedAt'],
    'examPapers': ['examDate'],
    'examAttempts': ['finishedAt'],
  };

  static void validate(Map<String, dynamic> payload) {
    if (payload['format'] != 'bac_pro_backup_v1') {
      throw const FormatException('صيغة النسخة الاحتياطية غير مدعومة.');
    }
    _date(payload['createdAt'], 'createdAt');

    final tables = <String, List<Map<String, dynamic>>>{};
    for (final table in [..._requiredTables, ..._optionalTables]) {
      final raw = payload[table];
      if (raw == null && _optionalTables.contains(table)) {
        tables[table] = <Map<String, dynamic>>[];
        continue;
      }
      if (raw is! List || raw.length > 100000) {
        throw FormatException('قائمة البيانات غير صالحة: ' + table);
      }
      final rows = <Map<String, dynamic>>[];
      final ids = <int>{};
      for (final item in raw) {
        if (item is! Map || item.keys.any((key) => key is! String)) {
          throw FormatException('سجل غير صالح ضمن: ' + table);
        }
        final row = Map<String, dynamic>.from(item);
        final id = _positiveInt(row, 'id', table);
        if (!ids.add(id)) {
          throw FormatException('معرّف مكرر ضمن: ' + table);
        }
        _validateRow(table, row);
        rows.add(row);
      }
      tables[table] = rows;
    }
    _validateReferences(tables);
    _validateUniqueValues(tables);
    _validateExamAttempts(tables);
    _validatePracticeAttempts(tables);
  }

  static void _validateRow(String table, Map<String, dynamic> row) {
    for (final field in _requiredInts[table] ?? const <String>[]) {
      _integer(row, field, table);
    }
    for (final field in _nullableInts[table] ?? const <String>[]) {
      final value = row[field];
      if (value != null && value is! int) {
        throw FormatException('قيمة رقمية غير صالحة ضمن: ' + table);
      }
    }
    for (final field in _requiredStrings[table] ?? const <String>[]) {
      _string(row, field, table);
    }
    for (final field in _nullableStrings[table] ?? const <String>[]) {
      final value = row[field];
      if (value != null && value is! String) {
        throw FormatException('قيمة نصية غير صالحة ضمن: ' + table);
      }
    }
    for (final field in _requiredBools[table] ?? const <String>[]) {
      if (row[field] is! bool) {
        throw FormatException('قيمة منطقية غير صالحة ضمن: ' + table);
      }
    }
    for (final field in _nullableDates[table] ?? const <String>[]) {
      final value = row[field];
      if (value != null && value != '') _date(value, field);
    }
    switch (table) {
      case 'subjects':
      case 'lessons':
      case 'tasks':
      case 'notes':
      case 'formulas':
      case 'mistakes':
      case 'curriculumDocuments':
        _date(row['createdAt'], 'createdAt');
        _date(row['updatedAt'], 'updatedAt');
        break;
      case 'flashcards':
      case 'questions':
      case 'reviews':
      case 'studySessions':
      case 'curriculumChunks':
      case 'examPapers':
      case 'examQuestions':
        _date(row['createdAt'], 'createdAt');
        break;
      case 'examAttempts':
        _date(row['startedAt'], 'startedAt');
        break;
      case 'examAttemptAnswers':
        _date(row['answeredAt'], 'answeredAt');
        break;
      case 'practiceAttempts':
        _date(row['occurredAt'], 'occurredAt');
        break;
    }
  }

  static void _validateReferences(Map<String, List<Map<String, dynamic>>> t) {
    _reference(t, 'lessons', 'subjectId', 'subjects', required: true);
    _reference(t, 'tasks', 'subjectId', 'subjects');
    _reference(t, 'tasks', 'lessonId', 'lessons');
    _reference(t, 'notes', 'subjectId', 'subjects');
    _reference(t, 'notes', 'lessonId', 'lessons');
    _reference(t, 'formulas', 'subjectId', 'subjects');
    _reference(t, 'formulas', 'lessonId', 'lessons');
    _reference(t, 'flashcards', 'subjectId', 'subjects');
    _reference(t, 'flashcards', 'lessonId', 'lessons');
    _reference(t, 'questions', 'subjectId', 'subjects');
    _reference(t, 'questions', 'lessonId', 'lessons');
    _reference(t, 'mistakes', 'questionId', 'questions');
    _reference(t, 'mistakes', 'subjectId', 'subjects');
    _reference(t, 'mistakes', 'lessonId', 'lessons');
    _reference(t, 'reviews', 'flashcardId', 'flashcards');
    _reference(t, 'reviews', 'mistakeId', 'mistakes');
    _reference(t, 'studySessions', 'subjectId', 'subjects');
    _reference(t, 'studySessions', 'lessonId', 'lessons');
    _reference(t, 'curriculumDocuments', 'subjectId', 'subjects');
    _reference(t, 'curriculumDocuments', 'lessonId', 'lessons');
    _reference(t, 'curriculumChunks', 'documentId', 'curriculumDocuments', required: true);
    _reference(t, 'curriculumChunks', 'subjectId', 'subjects');
    _reference(t, 'curriculumChunks', 'lessonId', 'lessons');
    _reference(t, 'examPapers', 'subjectId', 'subjects');
    _reference(t, 'examPapers', 'questionDocumentId', 'curriculumDocuments');
    _reference(t, 'examPapers', 'solutionDocumentId', 'curriculumDocuments');
    _reference(t, 'examPapers', 'markingRubricDocumentId', 'curriculumDocuments');
    _reference(t, 'examQuestions', 'paperId', 'examPapers', required: true);
    _reference(t, 'examQuestions', 'sourceQuestionId', 'questions');
    _reference(t, 'examQuestions', 'lessonId', 'lessons');
    _reference(t, 'examAttempts', 'paperId', 'examPapers');
    _reference(t, 'examAttemptAnswers', 'attemptId', 'examAttempts', required: true);
    _reference(t, 'examAttemptAnswers', 'questionId', 'examQuestions', required: true);
    _reference(t, 'practiceAttempts', 'questionId', 'questions', required: true);
    _reference(t, 'practiceAttempts', 'subjectId', 'subjects');
    _reference(t, 'practiceAttempts', 'lessonId', 'lessons');
  }

  static void _reference(
    Map<String, List<Map<String, dynamic>>> tables,
    String source,
    String field,
    String target, {
    bool required = false,
  }) {
    final targetIds = tables[target]!.map((row) => row['id'] as int).toSet();
    for (final row in tables[source]!) {
      final value = row[field];
      if (value == null) {
        if (required) {
          throw FormatException('مرجع إلزامي مفقود ضمن: ' + source);
        }
      } else if (!targetIds.contains(value)) {
        throw FormatException('مرجع غير موجود ضمن: ' + source);
      }
    }
  }

  static void _validateUniqueValues(Map<String, List<Map<String, dynamic>>> t) {
    final hashes = <String>{};
    for (final row in t['curriculumDocuments']!) {
      if (!hashes.add((row['sha256'] as String).toLowerCase())) {
        throw const FormatException('توجد وثائق مكررة في النسخة الاحتياطية.');
      }
    }
    final answerKeys = <String>{};
    for (final row in t['examAttemptAnswers']!) {
      final key = (row['attemptId'] as int).toString() + ':' +
          (row['questionId'] as int).toString();
      if (!answerKeys.add(key)) {
        throw const FormatException('توجد إجابات مكررة في المحاولة نفسها.');
      }
    }
  }

  static void _validateExamAttempts(Map<String, List<Map<String, dynamic>>> t) {
    final attempts = <int, Map<String, dynamic>>{
      for (final row in t['examAttempts']!) row['id'] as int: row,
    };
    final questions = <int, Map<String, dynamic>>{
      for (final row in t['examQuestions']!) row['id'] as int: row,
    };
    for (final attempt in attempts.values) {
      final total = attempt['totalQuestions'] as int;
      final answered = attempt['answeredQuestions'] as int;
      final correct = attempt['correctQuestions'] as int;
      final duration = attempt['durationSeconds'] as int;
      if (total <= 0 || answered < 0 || answered > total ||
          correct < 0 || correct > answered || duration < 0) {
        throw const FormatException('ملخص محاولة امتحان غير متسق.');
      }
    }
    final answerCounts = <int, int>{};
    for (final answer in t['examAttemptAnswers']!) {
      final attemptId = answer['attemptId'] as int;
      final attempt = attempts[attemptId]!;
      final question = questions[answer['questionId'] as int]!;
      answerCounts.update(attemptId, (count) => count + 1, ifAbsent: () => 1);
      final paperId = attempt['paperId'];
      if (paperId != null && question['paperId'] != paperId) {
        throw const FormatException('إجابة مرتبطة بورقة امتحان مختلفة.');
      }
    }
    for (final entry in answerCounts.entries) {
      if (entry.value > (attempts[entry.key]!['totalQuestions'] as int)) {
        throw const FormatException('عدد الإجابات يتجاوز عدد أسئلة المحاولة.');
      }
    }
  }

  static void _validatePracticeAttempts(
    Map<String, List<Map<String, dynamic>>> tables,
  ) {
    final questions = <int, Map<String, dynamic>>{
      for (final row in tables['questions']!) row['id'] as int: row,
    };
    const allowedSources = {'practice', 'diagnostic', 'smart_exam', 'tutor'};
    for (final attempt in tables['practiceAttempts']!) {
      final responseTime = attempt['responseTimeSeconds'] as int;
      final difficulty = attempt['difficulty'] as int;
      final hints = attempt['hintsUsed'] as int;
      final confidence = attempt['confidence'] as int?;
      if (responseTime < 0 || responseTime > 86400 ||
          difficulty < 1 || difficulty > 3 || hints < 0 ||
          (confidence != null && (confidence < 1 || confidence > 5)) ||
          !allowedSources.contains(attempt['source'])) {
        throw const FormatException('بيانات محاولة تدريب غير متسقة.');
      }
      final question = questions[attempt['questionId'] as int]!;
      if (attempt['subjectId'] != null &&
          attempt['subjectId'] != question['subjectId']) {
        throw const FormatException('المادة المرتبطة بمحاولة التدريب لا تطابق السؤال.');
      }
      if (attempt['lessonId'] != null &&
          attempt['lessonId'] != question['lessonId']) {
        throw const FormatException('الدرس المرتبط بمحاولة التدريب لا يطابق السؤال.');
      }
    }
  }

  static int _positiveInt(Map<String, dynamic> row, String field, String table) {
    final value = row[field];
    if (value is! int || value <= 0) {
      throw FormatException('معرّف غير صالح ضمن: ' + table);
    }
    return value;
  }

  static int _integer(Map<String, dynamic> row, String field, String table) {
    final value = row[field];
    if (value is! int) {
      throw FormatException('قيمة رقمية مطلوبة ضمن: ' + table);
    }
    return value;
  }

  static String _string(Map<String, dynamic> row, String field, String table) {
    final value = row[field];
    if (value is! String) {
      throw FormatException('قيمة نصية مطلوبة ضمن: ' + table);
    }
    return value;
  }

  static void _date(dynamic value, String field) {
    if (value is! String || DateTime.tryParse(value) == null) {
      throw FormatException('تاريخ غير صالح: ' + field);
    }
  }
}
