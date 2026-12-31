import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bac_pro/core/services/lesson_prerequisite_store.dart';

void main() {
  group('LessonPrerequisiteStore', () {
    test('decodes valid relationships and removes duplicates and self edges', () {
      expect(LessonPrerequisiteStore.decode('{"10":[2,2,10,"3"],"11":[],"bad":[1],"12":["x",4]}'), {10: [2, 3], 12: [4]});
    });
    test('malformed or non-object payloads safely become empty', () {
      expect(LessonPrerequisiteStore.decode('{bad'), isEmpty);
      expect(LessonPrerequisiteStore.decode('[]'), isEmpty);
      expect(LessonPrerequisiteStore.decode(null), isEmpty);
    });
    test('encoding is normalized and omits invalid edges', () {
      expect(LessonPrerequisiteStore.encode({8: [4, 4, 8, -1, 2], -3: [1], 9: []}), '{"8":[2,4]}');
    });
    test('reads and writes relationships independently per branch', () async {
      SharedPreferences.setMockInitialValues({});
      const store = LessonPrerequisiteStore();
      await store.setForLesson(branch: 'scientific', lessonId: 10, prerequisiteIds: [2, 3, 10, 2]);
      await store.setForLesson(branch: 'literary', lessonId: 10, prerequisiteIds: [7]);
      expect(await store.read('scientific'), {10: [2, 3]});
      expect(await store.read('literary'), {10: [7]});
      await store.setForLesson(branch: 'scientific', lessonId: 10, prerequisiteIds: []);
      expect(await store.read('scientific'), isEmpty);
      expect(await store.read('literary'), {10: [7]});
    });
    test('concurrent edge toggles preserve every latest mutation', () async {
      SharedPreferences.setMockInitialValues({});
      const store = LessonPrerequisiteStore();
      await Future.wait([
        store.setPrerequisite(
          branch: 'scientific',
          lessonId: 20,
          prerequisiteId: 1,
          enabled: true,
        ),
        store.setPrerequisite(
          branch: 'scientific',
          lessonId: 20,
          prerequisiteId: 2,
          enabled: true,
        ),
        store.setPrerequisite(
          branch: 'scientific',
          lessonId: 20,
          prerequisiteId: 3,
          enabled: true,
        ),
      ]);
      expect(await store.read('scientific'), {20: [1, 2, 3]});
      await Future.wait([
        store.setPrerequisite(
          branch: 'scientific',
          lessonId: 20,
          prerequisiteId: 2,
          enabled: false,
        ),
        store.setPrerequisite(
          branch: 'scientific',
          lessonId: 20,
          prerequisiteId: 4,
          enabled: true,
        ),
      ]);
      expect(await store.read('scientific'), {20: [1, 3, 4]});
    });
    test('keys are isolated by branch', () {
      expect(LessonPrerequisiteStore.storageKey('scientific'), 'lesson_prerequisites_v1_scientific');
      expect(LessonPrerequisiteStore.storageKey('literary'), isNot(LessonPrerequisiteStore.storageKey('scientific')));
    });
    test('parallel mutations remain isolated across branches', () async {
      SharedPreferences.setMockInitialValues({});
      const store = LessonPrerequisiteStore();
      await Future.wait([
        store.setPrerequisite(
          branch: 'scientific',
          lessonId: 30,
          prerequisiteId: 1,
          enabled: true,
        ),
        store.setPrerequisite(
          branch: 'literary',
          lessonId: 30,
          prerequisiteId: 9,
          enabled: true,
        ),
      ]);
      expect(await store.read('scientific'), {30: [1]});
      expect(await store.read('literary'), {30: [9]});
    });

    test('rejects invalid lesson and prerequisite identifiers', () async {
      const store = LessonPrerequisiteStore();
      await expectLater(
        store.setForLesson(
          branch: 'scientific',
          lessonId: 0,
          prerequisiteIds: [1],
        ),
        throwsArgumentError,
      );
      await expectLater(
        store.setPrerequisite(
          branch: 'scientific',
          lessonId: 5,
          prerequisiteId: 5,
          enabled: true,
        ),
        throwsArgumentError,
      );
      await expectLater(
        store.setPrerequisite(
          branch: 'scientific',
          lessonId: 5,
          prerequisiteId: -1,
          enabled: true,
        ),
        throwsArgumentError,
      );
    });

  });
}
