import 'package:bac_pro/core/auth/auth_api.dart';
import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/database/database_repositories.dart';
import 'package:bac_pro/features/exams/exam_engine_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('auth response hardening', () {
    test('rejects malformed session responses', () {
      expect(
        () => AuthSession.fromJson(const <String, dynamic>{}),
        throwsA(isA<AuthApiException>()),
      );
      expect(
        () => AuthSession.fromJson({
          'accessToken': 'access',
          'refreshToken': 'refresh',
          'user': {'id': 1, 'email': ''},
        }),
        throwsA(isA<AuthApiException>()),
      );
    });

    test('normalizes and bounds valid session responses', () {
      final session = AuthSession.fromJson({
        'accessToken': 'access',
        'refreshToken': 'refresh',
        'expiresIn': -1,
        'user': {
          'id': 42,
          'email': ' Student@Example.COM ',
          'emailVerified': true,
        },
      });

      expect(session.userId, '42');
      expect(session.email, 'student@example.com');
      expect(session.emailVerified, isTrue);
      expect(session.expiresIn, 900);
    });
  });

  test('adaptive exam duration stays within safe bounds', () {
    expect(
      ExamEngineService.buildBlueprint(
        totalQuestions: 10,
        availableMinutes: 1,
      ).durationMinutes,
      15,
    );
    expect(
      ExamEngineService.buildBlueprint(
        totalQuestions: 10,
        availableMinutes: 999,
      ).durationMinutes,
      480,
    );
  });

  group('database action validation', () {
    late AppDatabase db;
    late DatabaseActions actions;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      actions = DatabaseActions(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('rejects empty user-facing content', () {
      expect(
        () => actions.addSubject(name: '   '),
        throwsArgumentError,
      );
      expect(
        () => actions.addLesson(subjectId: 1, title: '   '),
        throwsArgumentError,
      );
      expect(
        () => actions.addTask(title: '   '),
        throwsArgumentError,
      );
      expect(
        () => actions.addQuestion(question: '   ', answer: 'جواب'),
        throwsArgumentError,
      );
      expect(
        () => actions.addFlashcard(front: 'سؤال', back: '   '),
        throwsArgumentError,
      );
    });

    test('rejects invalid session ordering and color', () {
      expect(
        () => actions.addSubject(name: 'رياضيات', colorHex: 'blue'),
        throwsArgumentError,
      );
      expect(
        () => actions.addStudySession(
          startedAt: DateTime(2026, 1, 2, 10),
          endedAt: DateTime(2026, 1, 2, 9),
          durationMinutes: 30,
        ),
        throwsArgumentError,
      );
    });
  });
}
