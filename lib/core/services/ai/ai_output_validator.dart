class AIOutputValidator {
  const AIOutputValidator._();

  static List<Map<String, dynamic>> validateQuestions(
    List<Map<String, dynamic>> items,
  ) {
    final seen = <String>{};
    final valid = <Map<String, dynamic>>[];
    for (final item in items) {
      final question = item['question']?.toString().trim() ?? '';
      final answer = item['answer']?.toString().trim() ?? '';
      if (question.length < 4 || answer.isEmpty) continue;
      final key = question.toLowerCase();
      if (!seen.add(key)) continue;
      final options = item['options'] is List
          ? (item['options'] as List).map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
          : <String>[];
      if (options.isNotEmpty && !options.contains(answer)) continue;
      final difficulty = int.tryParse(item['difficulty']?.toString() ?? '') ?? 2;
      valid.add({...item, 'question': question, 'answer': answer, 'options': options, 'difficulty': difficulty.clamp(1, 3)});
    }
    return valid;
  }

  static List<Map<String, dynamic>> validateFlashcards(
    List<Map<String, dynamic>> items,
  ) {
    final seen = <String>{};
    return items.where((item) {
      final front = item['front']?.toString().trim() ?? '';
      final back = item['back']?.toString().trim() ?? '';
      final key = front.toLowerCase();
      return front.length >= 2 && back.isNotEmpty && seen.add(key);
    }).map((item) => {...item, 'front': item['front'].toString().trim(), 'back': item['back'].toString().trim()}).toList();
  }
}