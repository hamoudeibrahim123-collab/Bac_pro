import 'dart:io';

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../database/app_database.dart';

class CurriculumDocumentScreen extends StatelessWidget {
  const CurriculumDocumentScreen({super.key, required this.document});

  final CurriculumDocument document;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(document.title)),
      body: FutureBuilder<bool>(
        future: File(document.localPath).exists(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data != true) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'ملف PDF الأصلي غير موجود على هذا الجهاز.\n'
                  'يمكنك إعادة استيراد الملف من شاشة مصادر المنهاج، '
                  'بينما تبقى البيانات المفهرسة محفوظة.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return PdfViewer.file(
            document.localPath,
            params: const PdfViewerParams(maxScale: 6),
          );
        },
      ),
    );
  }
}
