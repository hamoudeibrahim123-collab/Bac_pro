import 'dart:io';

import 'package:path/path.dart' as p;

import '../../security/secure_file_guard.dart';
import '../../../database/app_database.dart';

class SecurityAuditResult {
  const SecurityAuditResult({
    required this.checked,
    required this.ok,
    required this.failed,
    required this.missing,
  });
  final int checked, ok, failed, missing;
}

class SecurityAuditService {
  SecurityAuditService(this.db);
  final AppDatabase db;
  Future<SecurityAuditResult> scanCurriculumFiles() async {
    final docs = await db.select(db.curriculumDocuments).get();
    var ok = 0, failed = 0, missing = 0;
    for (final d in docs) {
      try {
        if (!await File(d.localPath).exists()) {
          missing++;
          continue;
        }
        await SecureFileGuard.verifyExistingPdf(d.localPath, d.sha256);
        ok++;
      } catch (_) {
        failed++;
      }
    }
    return SecurityAuditResult(
      checked: docs.length,
      ok: ok,
      failed: failed,
      missing: missing,
    );
  }

  String safeDisplayPath(String path) => p.basename(path);
}
