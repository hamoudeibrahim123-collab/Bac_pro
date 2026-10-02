import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

class SecureFileGuard {
  static const int maxPdfBytes = 100 * 1024 * 1024;
  static const int maxBackupBytes = 20 * 1024 * 1024;
  static const int maxTextImportBytes = 10 * 1024 * 1024;

  static String sha256Bytes(Uint8List bytes) =>
      sha256.convert(bytes).toString();

  static void validatePdf(String name, Uint8List bytes) {
    final extension = p.extension(name).toLowerCase();
    if (extension != '.pdf') {
      throw const FormatException('يسمح باستيراد ملفات PDF فقط.');
    }
    if (bytes.isEmpty || bytes.length > maxPdfBytes) {
      throw const FormatException('حجم ملف PDF غير مسموح أو الملف فارغ.');
    }
    final header = ascii.decode(
      bytes.length >= 5 ? bytes.sublist(0, 5) : bytes,
      allowInvalid: true,
    );
    if (header != '%PDF-') {
      throw const FormatException('الملف لا يحمل ترويسة PDF صحيحة.');
    }
  }

  static String validateBackupText(String name, String content) {
    if (p.extension(name).toLowerCase() != '.json') {
      throw const FormatException('ملف النسخة الاحتياطية يجب أن يكون JSON.');
    }
    final bytes = utf8.encode(content);
    if (bytes.isEmpty || bytes.length > maxBackupBytes) {
      throw const FormatException('حجم النسخة الاحتياطية غير مسموح.');
    }
    if (content.contains(String.fromCharCode(0))) {
      throw const FormatException('ملف النسخة يحتوي بيانات غير صالحة.');
    }
    return content;
  }

  static void validateTextImport(String name, Uint8List bytes) {
    final extension = p.extension(name).toLowerCase();
    if (extension != '.txt' && extension != '.md') {
      throw const FormatException('يسمح باستيراد ملفات TXT و Markdown فقط.');
    }
    if (bytes.isEmpty || bytes.length > maxTextImportBytes) {
      throw const FormatException('حجم المادة النصية غير مسموح أو الملف فارغ.');
    }
    if (bytes.contains(0)) {
      throw const FormatException('الملف النصي يحتوي بيانات غير صالحة.');
    }
  }

  static String safeFileName(String name) {
    final cleaned = name
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    var base = cleaned.isEmpty ? 'document.pdf' : cleaned;
    base = p.basename(base);
    base = base.replaceFirst(RegExp(r'^\\.+'), '');
    if (base.isEmpty) base = 'document.pdf';
    final limited = base.length > 120 ? base.substring(0, 120) : base;
    return limited;
  }

  static bool isInsideDirectory(String filePath, String directoryPath) {
    final file = p.normalize(p.absolute(filePath));
    final directory = p.normalize(p.absolute(directoryPath));
    return file == directory || p.isWithin(directory, file);
  }

  static Future<void> verifyExistingPdf(
    String path,
    String expectedSha256,
  ) async {
    final file = File(path);
    if (!await file.exists()) {
      throw const FileSystemException('ملف المنهاج المحلي غير موجود.');
    }
    final length = await file.length();
    if (length <= 0 || length > maxPdfBytes) {
      throw const FormatException('حجم ملف المنهاج المحلي غير صالح.');
    }
    final bytes = await file.readAsBytes();
    validatePdf(p.basename(path), bytes);
    final digest = sha256Bytes(bytes);
    if (digest != expectedSha256) {
      throw const FormatException(
        'توقيع الملف SHA-256 لا يطابق السجل المحفوظ.',
      );
    }
  }
}
