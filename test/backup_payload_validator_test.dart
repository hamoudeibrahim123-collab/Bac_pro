import 'package:flutter_test/flutter_test.dart';

import 'package:bac_pro/core/services/backup/backup_payload_validator.dart';

Map<String, dynamic> emptyBackup() => {
  'format': 'bac_pro_backup_v1',
  'createdAt': '2026-11-13T10:00:00.000',
  'subjects': <dynamic>[],
  'lessons': <dynamic>[],
  'tasks': <dynamic>[],
  'flashcards': <dynamic>[],
  'questions': <dynamic>[],
  'mistakes': <dynamic>[],
  'reviews': <dynamic>[],
  'studySessions': <dynamic>[],
  'curriculumDocuments': <dynamic>[],
  'curriculumChunks': <dynamic>[],
  'examPapers': <dynamic>[],
  'examQuestions': <dynamic>[],
};

void main() {
  test('accepts a valid empty legacy backup and optional newer tables', () {
    expect(() => BackupPayloadValidator.validate(emptyBackup()), returnsNormally);
  });

  test('rejects a missing required collection before restore', () {
    final payload = emptyBackup()..remove('lessons');
    expect(() => BackupPayloadValidator.validate(payload), throwsFormatException);
  });

  test('rejects duplicate primary keys', () {
    final payload = emptyBackup();
    payload['subjects'] = [
      {
        'id': 1,
        'name': 'رياضيات',
        'colorHex': '#123456',
        'coefficient': 5,
        'targetMastery': 80,
        'createdAt': '2026-11-01T10:00:00.000',
        'updatedAt': '2026-11-01T10:00:00.000',
      },
      {
        'id': 1,
        'name': 'فيزياء',
        'colorHex': '#123456',
        'coefficient': 4,
        'targetMastery': 80,
        'createdAt': '2026-11-01T10:00:00.000',
        'updatedAt': '2026-11-01T10:00:00.000',
      },
    ];
    expect(() => BackupPayloadValidator.validate(payload), throwsFormatException);
  });

  test('rejects orphan lessons before touching existing student data', () {
    final payload = emptyBackup();
    payload['lessons'] = [
      {
        'id': 8,
        'subjectId': 99,
        'title': 'درس يتيم',
        'mastery': 20,
        'estimatedMinutes': 30,
        'createdAt': '2026-11-01T10:00:00.000',
        'updatedAt': '2026-11-01T10:00:00.000',
      },
    ];
    expect(() => BackupPayloadValidator.validate(payload), throwsFormatException);
  });

  test('rejects impossible exam attempt aggregates', () {
    final payload = emptyBackup();
    payload['examAttempts'] = [
      {
        'id': 3,
        'title': 'محاولة',
        'totalQuestions': 5,
        'answeredQuestions': 4,
        'correctQuestions': 5,
        'durationSeconds': 90,
        'startedAt': '2026-11-01T10:00:00.000',
      },
    ];
    expect(() => BackupPayloadValidator.validate(payload), throwsFormatException);
  });
}
