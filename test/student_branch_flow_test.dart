import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bac_pro/features/onboarding/onboarding_screen.dart';

void main() {
  testWidgets('student branch onboarding flow is reachable', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    await tester.pumpWidget(MaterialApp(home: OnboardingScreen(key: ValueKey(branch))));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.text('خلّينا نبني خطة تناسبك'), findsOneWidget);
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();

    expect(find.text('ما هو فرعك الدراسي؟'), findsOneWidget);
    expect(find.text('علمي'), findsOneWidget);
    expect(find.text('أدبي'), findsOneWidget);

    await tester.tap(find.text('علمي').first);
    await tester.pumpAndSettle();

    final next = find.text('التالي');
    expect(next, findsOneWidget);
    await tester.tap(next);
    await tester.pumpAndSettle();

    expect(find.text('موعد الامتحان'), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getString('onboarding_branch'),
      'علمي',
    );
  });
  testWidgets('next action stays visible after either branch selection', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final branch in ['علمي', 'أدبي']) {
      await prefs.clear();
      await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));
      await tester.pumpAndSettle();

      expect(find.text('خلّينا نبني خطة تناسبك'), findsOneWidget);
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      expect(find.text('ما هو فرعك الدراسي؟'), findsOneWidget);
      await tester.tap(find.text(branch), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(find.text('التالي'), findsOneWidget);
      expect(tester.getSize(find.text('التالي')), isNot(Size.zero));
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(find.text('موعد الامتحان'), findsOneWidget);
    }
  });

  testWidgets('onboarding fits a compact phone without overflow', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.text('خلّينا نبني خطة تناسبك'), findsOneWidget);
    expect(find.text('التالي'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();

    expect(find.text('ما هو فرعك الدراسي؟'), findsOneWidget);
    expect(find.text('التالي'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

}
