import 'package:flutter_test/flutter_test.dart';

import '../lib/core/theme/app_theme.dart';

void main() {
  group('AppTheme brand palette', () {
    test('light theme uses the navy and gold identity', () {
      final theme = AppTheme.light();

      expect(theme.colorScheme.primary, AppTheme.primary);
      expect(theme.colorScheme.secondary, AppTheme.accentGold);
      expect(theme.scaffoldBackgroundColor, AppTheme.backgroundLight);
      expect(theme.filledButtonTheme.style?.backgroundColor?.resolve({}),
          AppTheme.accentGold);
    });

    test('dark theme keeps navy surfaces and readable gold actions', () {
      final theme = AppTheme.dark();

      expect(theme.scaffoldBackgroundColor, AppTheme.backgroundDark);
      expect(theme.cardTheme.color, AppTheme.darkBlueSoft);
      expect(theme.colorScheme.secondary, AppTheme.accentGold);
      expect(theme.filledButtonTheme.style?.foregroundColor?.resolve({}),
          AppTheme.darkBlue);
    });
  });
}
