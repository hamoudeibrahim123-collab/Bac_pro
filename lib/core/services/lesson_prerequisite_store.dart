import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'student_branch_context.dart';

/// Branch-scoped local storage for lesson prerequisite edges.
class LessonPrerequisiteStore {
  const LessonPrerequisiteStore();

  static const storageVersion = 1;
  static final Map<String, Future<void>> _writeQueues = {};

  static String storageKey(String? branch) =>
      'lesson_prerequisites_v${storageVersion}_${branch ?? 'default'}';

  static Map<int, List<int>> decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      final result = <int, List<int>>{};
      for (final entry in decoded.entries) {
        final lessonId = int.tryParse(entry.key.toString());
        if (lessonId == null || lessonId <= 0 || entry.value is! List) continue;
        final ids = <int>{};
        for (final value in entry.value as List) {
          final id = value is int ? value : int.tryParse(value.toString());
          if (id != null && id > 0 && id != lessonId) ids.add(id);
        }
        if (ids.isNotEmpty) result[lessonId] = ids.toList()..sort();
      }
      return Map.unmodifiable(result);
    } catch (_) {
      return const {};
    }
  }

  static String encode(Map<int, List<int>> relationships) {
    final normalized = <String, List<int>>{};
    for (final entry in relationships.entries) {
      if (entry.key <= 0) continue;
      final ids = entry.value
          .where((id) => id > 0 && id != entry.key)
          .toSet()
          .toList()
        ..sort();
      if (ids.isNotEmpty) normalized['${entry.key}'] = ids;
    }
    return jsonEncode(normalized);
  }

  Future<Map<int, List<int>>> read(String? branch) async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(storageKey(branch)));
  }

  Future<void> write(String? branch, Map<int, List<int>> relationships) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey(branch), encode(relationships));
  }

  /// Serializes a mutation per branch and reads the latest value inside the
  /// queue, preventing rapid checkbox changes from overwriting each other.
  Future<void> _mutate(
    String? branch,
    void Function(Map<int, List<int>> relationships) mutation,
  ) {
    final key = storageKey(branch);
    final previous = _writeQueues[key] ?? Future<void>.value();
    final next = previous.catchError((Object _) {}).then((_) async {
      final relationships = Map<int, List<int>>.from(await read(branch));
      mutation(relationships);
      await write(branch, relationships);
    });
    _writeQueues[key] = next;
    return next.whenComplete(() {
      if (identical(_writeQueues[key], next)) _writeQueues.remove(key);
    });
  }

  Future<void> setForLesson({
    required String? branch,
    required int lessonId,
    required Iterable<int> prerequisiteIds,
  }) async {
    if (lessonId <= 0) throw ArgumentError.value(lessonId, 'lessonId');
    final normalized = prerequisiteIds
        .where((id) => id > 0 && id != lessonId)
        .toSet()
        .toList()
      ..sort();
    await _mutate(branch, (relationships) {
      if (normalized.isEmpty) {
        relationships.remove(lessonId);
      } else {
        relationships[lessonId] = normalized;
      }
    });
  }

  Future<void> setPrerequisite({
    required String? branch,
    required int lessonId,
    required int prerequisiteId,
    required bool enabled,
  }) async {
    if (lessonId <= 0) throw ArgumentError.value(lessonId, 'lessonId');
    if (prerequisiteId <= 0 || prerequisiteId == lessonId) {
      throw ArgumentError.value(prerequisiteId, 'prerequisiteId');
    }
    await _mutate(branch, (relationships) {
      final ids = (relationships[lessonId] ?? const <int>[]).toSet();
      if (enabled) {
        ids.add(prerequisiteId);
      } else {
        ids.remove(prerequisiteId);
      }
      final sorted = ids.toList()..sort();
      if (sorted.isEmpty) {
        relationships.remove(lessonId);
      } else {
        relationships[lessonId] = sorted;
      }
    });
  }
}

final lessonPrerequisiteStoreProvider =
    Provider<LessonPrerequisiteStore>((ref) => const LessonPrerequisiteStore());

final lessonPrerequisitesProvider = FutureProvider<Map<int, List<int>>>((ref) async {
  final branch = await ref.watch(studentBranchProvider.future);
  return ref.watch(lessonPrerequisiteStoreProvider).read(branch);
});
