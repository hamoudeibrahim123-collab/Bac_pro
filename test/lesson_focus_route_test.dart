import 'package:flutter_test/flutter_test.dart';
import 'package:bac_pro/core/router/app_router.dart';

void main() {
  test('lesson focus route contains the requested lesson id', () {
    expect(AppRoutes.lessonFocusFor(410), '/lesson/410');
  });
}
