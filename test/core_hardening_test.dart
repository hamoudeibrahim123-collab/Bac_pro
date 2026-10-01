import 'package:bac_pro/core/auth/auth_api.dart';
import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/database/database_repositories.dart';
import 'package:bac_pro/features/exams/exam_engine_service.dart';
import 'package:bac_pro/features/subjects/data/subjects_repository.dart';
import 'package:bac_pro/features/flashcards/flashcards_repository.dart';
import 'package:bac_pro/features/mistakes/mistakes_repository.dart';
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

  test('repository boundaries reject empty study content and clamp metadata', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final subjects = SubjectsRepository(db);
    expect(
      () => subjects.addSubject(name: '   '),
      throwsA(isA<ArgumentError>()),
    );
    final subjectId = await subjects.addSubject(
      name: ' رياضيات ',
      coefficient: 99,
      targetMastery: 999,
    );
    final subject = await (db.select(db.subjects)
          ..where((t) => t.id.equals(subjectId)))
        .getSingle();
    expect(subject.name, 'رياضيات');
    expect(subject.coefficient, 20);
    expect(subject.targetMastery, 100);

    final cards = FlashcardsActions(db);
    expect(
      () => cards.add(front: ' ', back: 'جواب'),
      throwsA(isA<ArgumentError>()),
    );
    final cardId = await cards.add(
      subjectId: subjectId,
      front: ' سؤال ',
      back: ' جواب ',
      difficulty: 99,
    );
    final card = await (db.select(db.flashcards)
          ..where((t) => t.id.equals(cardId)))
        .getSingle();
    expect(card.front, 'سؤال');
    expect(card.back, 'جواب');
    expect(card.difficulty, 3);

    final mistakes = MistakesActions(db);
    expect(
      () => mistakes.add(category: '  '),
      throwsA(isA<ArgumentError>()),
    );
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
