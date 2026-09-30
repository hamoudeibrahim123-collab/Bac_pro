import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bac_pro/features/onboarding/onboarding_screen.dart';

void main() {
  testWidgets('student branch onboarding flow is reachable', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const OnboardingScreen(),
        ),
        GoRoute(
          path: '/dashboard',
          builder: (_, __) => const Scaffold(body: Text('dashboard')),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.text('خلّينا نبني خطة تناسبك'), findsOneWidget);
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();

    expect(find.text('ما هو فرعك الدراسي؟'), findsOneWidget);
    expect(find.text('علمي'), findsOneWidget);
    expect(find.text('أدبي'), findsOneWidget);

    await tester.tap(find.text('علمي').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('موعد الامتحان'), findsOneWidget);

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('ما الذي يهمك الآن؟'), findsOneWidget);

    await tester.tap(find.text('ابدأ الدراسة'));
    await tester.pumpAndSettle();

    expect(find.text('dashboard'), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getString('onboarding_branch'),
      'علمي',
    );

    router.dispose();
  });
}
