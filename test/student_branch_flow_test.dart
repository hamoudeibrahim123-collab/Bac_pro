import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bac_pro/core/theme/app_theme.dart';

import 'package:bac_pro/features/onboarding/onboarding_screen.dart';

void main() {
  testWidgets('student branch onboarding flow is reachable', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));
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
      await tester.pumpWidget(MaterialApp(home: OnboardingScreen(key: ValueKey(branch))));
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

  testWidgets('dark onboarding keeps the next action visibly painted', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('onboarding-test-root'),
        child: MaterialApp(
          theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.dark,
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أدبي'));
    await tester.pumpAndSettle();

    final action = find.byKey(const ValueKey('onboarding-next-action'));
    expect(action, findsOneWidget);
    expect(tester.getSize(action), const Size(288, 52));

    final decorated = tester.widget<DecoratedBox>(
      find.descendant(
        of: action,
        matching: find.byType(DecoratedBox),
      ).first,
    );
    final decoration = decorated.decoration as BoxDecoration;
    expect(decoration.color, const Color(0xFFB8C1FF));

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('onboarding-test-root')),
    );
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(bytes, isNotNull);

    final rect = tester.getRect(action);
    final sampleX = rect.left.round() + 12;
    final sampleY = rect.top.round() + 12;
    final offset = (sampleY * image.width + sampleX) * 4;
    final painted = Color.fromARGB(
      bytes!.getUint8(offset + 3),
      bytes.getUint8(offset),
      bytes.getUint8(offset + 1),
      bytes.getUint8(offset + 2),
    );
    expect(painted, const Color(0xFFB8C1FF));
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
