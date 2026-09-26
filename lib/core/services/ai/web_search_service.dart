import 'dart:convert';

import 'package:http/http.dart' as http;

class WebSearchResult {
  const WebSearchResult({
    required this.title,
    required this.url,
    required this.snippet,
    required this.source,
  });

  final String title;
  final String url;
  final String snippet;
  final String source;

  factory WebSearchResult.fromJson(Map<String, dynamic> json) {
    return WebSearchResult(
      title: json['title']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      snippet: json['snippet']?.toString() ?? '',
      source: json['source']?.toString() ?? '',
    );
  }
}

class WebSearchResponse {
  const WebSearchResponse({required this.results, required this.configured});

  final List<WebSearchResult> results;
  final bool configured;
}

class WebSearchService {
  WebSearchService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const apiUrl = String.fromEnvironment('BAC_PRO_API_URL');

  Future<WebSearchResponse> search(String query, {int count = 5}) async {
    final base = apiUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    if (base.isEmpty) {
      return const WebSearchResponse(results: [], configured: false);
    }
    final uri = Uri.parse('$base/v1/web/search')
        .replace(queryParameters: {'q': query.trim(), 'count': '$count'});
    final response = await _client
        .get(uri)
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw Exception(
        'تعذر الوصول إلى البحث الموثوق (${response.statusCode}).',
      );
    }
    final json = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    final rows = json['results'] is List ? json['results'] as List : const [];
    return WebSearchResponse(
      results: rows
          .whereType<Map>()
          .map((e) => WebSearchResult.fromJson(Map<String, dynamic>.from(e)))
          .where(
            (e) =>
                e.title.isNotEmpty && e.url.isNotEmpty && e.snippet.isNotEmpty,
          )
          .toList(),
      configured: json['configured'] == true,
    );
  }

  void dispose() => _client.close();
}
