import 'package:drift/drift.dart';

import '../../database/app_database.dart';

class CurriculumHit {
  const CurriculumHit({
    required this.documentId,
    required this.pageNumber,
    required this.title,
    required this.content,
    required this.score,
  });

  final int documentId;
  final int pageNumber;
  final String title;
  final String content;
  final int score;
}

class CurriculumRetrievalService {
  CurriculumRetrievalService(this.db);
  final AppDatabase db;

  Future<List<CurriculumHit>> search(
    String query, {
    int? subjectId,
    int? lessonId,
    int limit = 6,
  }) async {
    final normalizedQuery = _normalize(query);
    if (normalizedQuery.isEmpty) return const [];

    final terms = normalizedQuery
        .split(' ')
        .where((term) => term.length >= 2)
        .toSet()
        .toList();

    final rows = await (db.select(db.curriculumChunks).join([
      innerJoin(
        db.curriculumDocuments,
        db.curriculumDocuments.id.equalsExp(db.curriculumChunks.documentId),
      ),
    ])).get();

    final hits = <CurriculumHit>[];
    for (final row in rows) {
      final chunk = row.readTable(db.curriculumChunks);
      final document = row.readTable(db.curriculumDocuments);

      if (subjectId != null &&
          chunk.subjectId != subjectId &&
          document.subjectId != subjectId) {
        continue;
      }
      if (lessonId != null &&
          chunk.lessonId != lessonId &&
          document.lessonId != lessonId) {
        continue;
      }

      final text = chunk.normalizedText;
      var score = 0;
      if (text.contains(normalizedQuery)) score += 30;
      for (final term in terms) {
        if (text.contains(term)) score += 3;
        if (text.startsWith(term)) score += 1;
      }
      if (score == 0) continue;

      hits.add(
        CurriculumHit(
          documentId: document.id,
          pageNumber: chunk.pageNumber,
          title: document.title,
          content: chunk.content,
          score: score,
        ),
      );
    }

    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.take(limit).toList();
  }

  String buildContext(List<CurriculumHit> hits) {
    return hits
        .asMap()
        .entries
        .map((entry) {
          final index = entry.key + 1;
          final hit = entry.value;
          return '[المصدر $index: ' +
              hit.title +
              '، الوثيقة ' +
              hit.documentId.toString() +
              '، الصفحة ' +
              hit.pageNumber.toString() +
              ']\n' +
              hit.content;
        })
        .join('\n\n');
  }

  String _normalize(String input) => input
      .toLowerCase()
      .replaceAll(RegExp(r'[إأآٱ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'[\u064B-\u065F]'), '')
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
