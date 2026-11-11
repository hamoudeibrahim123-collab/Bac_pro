import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bac_pro/app/app.dart';

void main() {
  testWidgets('app boots through router without framework exceptions', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(const ProviderScope(child: BacProApp()));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Bac Pro'), findsOneWidget);
    expect(find.text('خلّينا نبني خطة تناسبك'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
