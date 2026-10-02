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

  static const _stopWords = <String>{
    'من',
    'في',
    'على',
    'الى',
    'إلى',
    'عن',
    'ما',
    'ماذا',
    'كيف',
    'هل',
    'هو',
    'هي',
    'هذا',
    'هذه',
    'ذلك',
    'تلك',
    'مع',
    'ثم',
    'او',
    'أو',
    'و',
    'يا',
  };

  Future<List<CurriculumHit>> search(
    String query, {
    int? subjectId,
    int? lessonId,
    int limit = 8,
  }) async {
    final normalizedQuery = _normalize(query);
    if (normalizedQuery.isEmpty) return const [];

    final safeLimit = limit.clamp(1, 20);
    final terms = normalizedQuery
        .split(' ')
        .where((term) => term.length >= 2 && !_stopWords.contains(term))
        .toSet()
        .toList();
    if (terms.isEmpty) return const [];

    // FTS5 performs candidate retrieval in SQLite. We intentionally keep the
    // existing domain scoring below so ranking semantics remain stable while
    // avoiding a full curriculum table scan on every query.
    final matchQuery = terms.map(_ftsTerm).join(' OR ');
    final candidateLimit = (safeLimit * 25).clamp(50, 2000);
    final sql = StringBuffer(
      'SELECT s.chunk_id FROM curriculum_search s '
      'JOIN curriculum_chunks c ON c.id = s.chunk_id '
      'JOIN curriculum_documents d ON d.id = s.document_id '
      'WHERE curriculum_search MATCH ?',
    );
    final variables = <Variable<Object>>[Variable.withString(matchQuery)];
    if (subjectId != null) {
      sql.write(' AND (c.subject_id = ? OR d.subject_id = ?)');
      variables
        ..add(Variable.withInt(subjectId))
        ..add(Variable.withInt(subjectId));
    }
    if (lessonId != null) {
      sql.write(' AND (c.lesson_id = ? OR d.lesson_id = ?)');
      variables
        ..add(Variable.withInt(lessonId))
        ..add(Variable.withInt(lessonId));
    }
    sql.write(' LIMIT ?');
    variables.add(Variable.withInt(candidateLimit));

    final candidateRows = await db.customSelect(
      sql.toString(),
      variables: variables,
    ).get();
    final candidateIds = candidateRows
        .map((row) => row.read<int>('chunk_id'))
        .toSet()
        .toList();
    if (candidateIds.isEmpty) return const [];

    final queryBuilder = db.select(db.curriculumChunks).join([
      innerJoin(
        db.curriculumDocuments,
        db.curriculumDocuments.id.equalsExp(db.curriculumChunks.documentId),
      ),
    ])..where(db.curriculumChunks.id.isIn(candidateIds));

    if (subjectId != null) {
      queryBuilder.where(
        db.curriculumChunks.subjectId.equals(subjectId) |
            db.curriculumDocuments.subjectId.equals(subjectId),
      );
    }
    if (lessonId != null) {
      queryBuilder.where(
        db.curriculumChunks.lessonId.equals(lessonId) |
            db.curriculumDocuments.lessonId.equals(lessonId),
      );
    }

    final rows = await queryBuilder.get();
    final hits = <CurriculumHit>[];
    for (final row in rows) {
      final chunk = row.readTable(db.curriculumChunks);
      final document = row.readTable(db.curriculumDocuments);
      final text = chunk.normalizedText;
      final title = _normalize(document.title);
      final tokenCount = terms.length;
      var matched = 0;
      var score = 0;

      if (text.contains(normalizedQuery)) score += 50;
      if (title.contains(normalizedQuery)) score += 20;

      for (final term in terms) {
        if (text.contains(term)) {
          matched++;
          score += 5;
        }
        if (title.contains(term)) score += 4;
        if (text.startsWith(term)) score += 2;
      }

      if (tokenCount > 0 && matched == tokenCount) score += 15;
      if (subjectId != null &&
          (chunk.subjectId == subjectId || document.subjectId == subjectId)) {
        score += 12;
      }
      if (lessonId != null &&
          (chunk.lessonId == lessonId || document.lessonId == lessonId)) {
        score += 15;
      }
      if (score < 10) continue;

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

    hits.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.pageNumber.compareTo(b.pageNumber);
    });
    return hits.take(safeLimit).toList(growable: false);
  }

  String _ftsTerm(String term) {
    final escaped = term.replaceAll('"', '""');
    return '"$escaped"';
  }

  String buildContext(List<CurriculumHit> hits) {
    final limited = hits.take(8).toList();
    return limited
        .asMap()
        .entries
        .map((entry) {
          final index = entry.key + 1;
          final hit = entry.value;
          return '[المصدر ' +
              index.toString() +
              ': ' +
              hit.title +
              '، الوثيقة ' +
              hit.documentId.toString() +
              '، الصفحة ' +
              hit.pageNumber.toString() +
              ', درجة المطابقة ' +
              hit.score.toString() +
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
