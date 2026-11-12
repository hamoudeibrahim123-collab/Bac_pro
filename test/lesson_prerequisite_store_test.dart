import 'package:flutter_test/flutter_test.dart';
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
    test('keys are isolated by branch', () {
      expect(LessonPrerequisiteStore.storageKey('scientific'), 'lesson_prerequisites_v1_scientific');
      expect(LessonPrerequisiteStore.storageKey('literary'), isNot(LessonPrerequisiteStore.storageKey('scientific')));
    });
  });
}
