import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bac_pro/core/theme/app_theme.dart';

void main() {
  test('BAC PRO light theme keeps the internal chrome on-brand', () {
    final theme = AppTheme.light();

    expect(theme.scaffoldBackgroundColor, AppTheme.backgroundLight);
    expect(theme.appBarTheme.backgroundColor, AppTheme.navyDeep);
    expect(theme.appBarTheme.foregroundColor, Colors.white);
    expect(theme.appBarTheme.titleTextStyle?.color, Colors.white);
    expect(theme.colorScheme.secondary, AppTheme.teal);
    expect(theme.navigationBarTheme.backgroundColor, AppTheme.navyDeep);
    expect(theme.navigationBarTheme.indicatorColor, AppTheme.gold);
  });

  test('BAC PRO dark theme keeps the same brand family', () {
    final theme = AppTheme.dark();

    expect(theme.scaffoldBackgroundColor, AppTheme.backgroundDark);
    expect(theme.appBarTheme.backgroundColor, AppTheme.navyDeep);
    expect(theme.appBarTheme.foregroundColor, Colors.white);
    expect(theme.colorScheme.secondary, const Color(0xFFFFD978));
    expect(theme.navigationBarTheme.backgroundColor, AppTheme.navyDeep);
    expect(theme.navigationBarTheme.indicatorColor, AppTheme.gold);
  });
}
