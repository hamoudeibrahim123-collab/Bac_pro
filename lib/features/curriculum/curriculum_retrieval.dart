import 'package:drift/drift.dart';

import '../../database/app_database.dart';

class CurriculumSearchResult {
  const CurriculumSearchResult({required this.chunk, required this.score});

  final CurriculumChunk chunk;
  final int score;
}

class CurriculumRetrievalService {
  CurriculumRetrievalService(this.db);

  final AppDatabase db;

  Future<List<CurriculumSearchResult>> search(
    String query, {
    int limit = 8,
    int? subjectId,
    int? lessonId,
  }) async {
    final normalizedQuery = _normalize(query);
    if (normalizedQuery.isEmpty) return const [];

    final terms = normalizedQuery
        .split(RegExp(r'\s+'))
        .where((term) => term.length >= 2)
        .toSet();

    final rows =
        await (db.select(db.curriculumChunks)..where((t) {
              Expression<bool> filter = const Constant(true);
              if (subjectId != null) {
                filter = filter & t.subjectId.equals(subjectId);
              }
              if (lessonId != null) {
                filter = filter & t.lessonId.equals(lessonId);
              }
              return filter;
            }))
            .get();

    final scored = <CurriculumSearchResult>[];
    for (final chunk in rows) {
      final text = _normalize(chunk.content);
      var score = text.contains(normalizedQuery) ? 30 : 0;
      if (text.startsWith(normalizedQuery)) score += 8;

      for (final term in terms) {
        if (text.contains(term)) score += 2;
        if (text.startsWith(term)) score += 1;
      }

      if (score > 0) {
        scored.add(CurriculumSearchResult(chunk: chunk, score: score));
      }
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(limit).toList();
  }

  String _normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[إأآٱ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[\u064B-\u065F]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
