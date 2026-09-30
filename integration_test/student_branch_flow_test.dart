import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bac_pro/app/app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('student branch onboarding and assessment flow is reachable', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    await tester.pumpWidget(const BacProApp());
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.text('اختر فرعك الدراسي'), findsOneWidget);
    expect(find.text('علمي'), findsOneWidget);
    expect(find.text('أدبي'), findsOneWidget);

    await tester.tap(find.text('علمي').first);
    await tester.pumpAndSettle();

    final next = find.text('التالي');
    expect(next, findsOneWidget);
    await tester.tap(next);
    await tester.pumpAndSettle();

    expect(find.text('ملف الدراسة'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('onboarding_branch'), 'علمي');
  });
}
