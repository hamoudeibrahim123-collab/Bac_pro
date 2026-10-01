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


}
