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
      body: PdfViewer.file(
        document.localPath,
        params: const PdfViewerParams(
          enableTextSelection: true,
          maxScale: 6,
        ),
      ),
    );
  }
}
