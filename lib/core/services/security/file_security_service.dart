import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

class FileSecurityResult {
  final bool safe;
  final String sha256;
  final String? reason;
  const FileSecurityResult({
    required this.safe,
    required this.sha256,
    this.reason,
  });
}

class FileSecurityService {
  static const maxPdfBytes = 50 * 1024 * 1024;
  static const maxBackupBytes = 25 * 1024 * 1024;

  static Future<FileSecurityResult> inspect(
    File file, {
    required String type,
  }) async {
    final stat = await file.stat();
    final digest = await sha256.bind(file.openRead()).first;
    final hash = digest.toString();
    if (stat.size <= 0)
      return FileSecurityResult(
        safe: false,
        sha256: hash,
        reason: 'الملف فارغ.',
      );
    final limit = type == 'pdf' ? maxPdfBytes : maxBackupBytes;
    if (stat.size > limit)
      return FileSecurityResult(
        safe: false,
        sha256: hash,
        reason: 'حجم الملف يتجاوز الحد الآمن.',
      );

    if (type == 'pdf') {
      final header = await file
          .openRead(0, 8)
          .fold<List<int>>([], (a, b) => a..addAll(b));
      if (!String.fromCharCodes(header).startsWith('%PDF-')) {
        return FileSecurityResult(
          safe: false,
          sha256: hash,
          reason: 'توقيع PDF غير صحيح.',
        );
      }
    }

    if (type == 'backup') {
      try {
        final sampleSize = stat.size.clamp(0, 1024 * 1024).toInt();
        final sample = await file
            .openRead(0, sampleSize)
            .fold<List<int>>([], (a, b) => a..addAll(b));
        final text = utf8.decode(sample, allowMalformed: false);
        final value = jsonDecode(text);
        if (value is! Map || value['format'] != 'bac_pro_backup_v1') {
          return FileSecurityResult(
            safe: false,
            sha256: hash,
            reason: 'صيغة النسخة غير موثوقة.',
          );
        }
      } catch (_) {
        return FileSecurityResult(
          safe: false,
          sha256: hash,
          reason: 'تعذر التحقق من JSON.',
        );
      }
    }
    return FileSecurityResult(safe: true, sha256: hash);
  }
}
