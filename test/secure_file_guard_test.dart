import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:bac_pro/core/security/secure_file_guard.dart';

void main() {
  test('accepts a PDF signature and rejects a renamed non-PDF', () {
    expect(
      () => SecureFileGuard.validatePdf(
        'lesson.pdf',
        Uint8List.fromList('%PDF-1.7 fake'.codeUnits),
      ),
      returnsNormally,
    );
    expect(
      () => SecureFileGuard.validatePdf(
        'lesson.pdf',
        Uint8List.fromList('MZ fake executable'.codeUnits),
      ),
      throwsFormatException,
    );
  });

  test('rejects non-json backup names', () {
    expect(
      () => SecureFileGuard.validateBackupText('backup.exe', '{}'),
      throwsFormatException,
    );
  });

  test('sanitizes path separators', () {
    expect(SecureFileGuard.safeFileName('../secret.pdf'), '.._secret.pdf');
  });
}
