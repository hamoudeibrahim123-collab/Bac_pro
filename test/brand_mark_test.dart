import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../lib/core/widgets/brand_mark.dart';

void main() {
  testWidgets('brand mark renders the supplied application artwork', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: BrandMark(size: 64))),
      ),
    );

    expect(find.byType(BrandMark), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.getSize(find.byType(BrandMark)), const Size(64, 64));
  });
}
