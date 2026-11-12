/// In-memory curriculum graph. Persistence is intentionally deferred until a
/// versioned Drift migration and import/restore strategy are ready.
class ConceptNode {
  const ConceptNode({
    required this.id,
    required this.title,
    required this.mastery,
    this.prerequisiteIds = const [],
    this.masteryThreshold = 70,
  });

  final String id;
  final String title;
  final int mastery;
  final List<String> prerequisiteIds;
  final int masteryThreshold;
}

enum ConceptGraphIssueType { duplicateId, missingPrerequisite, cycle }

class ConceptGraphIssue {
  const ConceptGraphIssue(this.type, this.conceptId, {this.relatedId});

  final ConceptGraphIssueType type;
  final String conceptId;
  final String? relatedId;
}

class PrerequisiteStatus {
  const PrerequisiteStatus({
    required this.isReady,
    required this.unmetConceptIds,
    required this.hasCycle,
    required this.hasMissingConcept,
  });

  final bool isReady;
  final List<String> unmetConceptIds;
  final bool hasCycle;
  final bool hasMissingConcept;
}

/// Validates and evaluates prerequisite relationships without mutating nodes.
class ConceptPrerequisiteGraph {
  ConceptPrerequisiteGraph(Iterable<ConceptNode> input)
      : this._(List.unmodifiable(input));

  ConceptPrerequisiteGraph._(this.nodes) : _byId = _index(nodes);

  final List<ConceptNode> nodes;
  final Map<String, ConceptNode> _byId;

  static Map<String, ConceptNode> _index(Iterable<ConceptNode> nodes) {
    final result = <String, ConceptNode>{};
    for (final node in nodes) {
      result.putIfAbsent(node.id, () => node);
    }
    return Map.unmodifiable(result);
  }

  List<ConceptGraphIssue> validate() {
    final issues = <ConceptGraphIssue>[];
    final seen = <String>{};
    for (final node in nodes) {
      if (!seen.add(node.id)) {
        issues.add(ConceptGraphIssue(
          ConceptGraphIssueType.duplicateId,
          node.id,
        ));
      }
      for (final prerequisiteId in node.prerequisiteIds) {
        if (!_byId.containsKey(prerequisiteId)) {
          issues.add(ConceptGraphIssue(
            ConceptGraphIssueType.missingPrerequisite,
            node.id,
            relatedId: prerequisiteId,
          ));
        }
      }
    }

    final visited = <String>{};
    final active = <String>{};
    final reportedCycles = <String>{};
    void visit(String id) {
      if (active.contains(id)) {
        if (reportedCycles.add(id)) {
          issues.add(ConceptGraphIssue(ConceptGraphIssueType.cycle, id));
        }
        return;
      }
      if (!visited.add(id)) return;
      active.add(id);
      final node = _byId[id];
      if (node != null) {
        for (final dependency in node.prerequisiteIds) {
          if (_byId.containsKey(dependency)) visit(dependency);
        }
      }
      active.remove(id);
    }

    for (final id in _byId.keys) {
      visit(id);
    }
    return List.unmodifiable(issues);
  }

  PrerequisiteStatus statusFor(String conceptId) {
    if (!_byId.containsKey(conceptId)) {
      return const PrerequisiteStatus(
        isReady: false,
        unmetConceptIds: [],
        hasCycle: false,
        hasMissingConcept: true,
      );
    }

    final unmet = <String>{};
    final visited = <String>{};
    final active = <String>{};
    var hasCycle = false;
    var hasMissing = false;

    void inspect(String id) {
      if (active.contains(id)) {
        hasCycle = true;
        unmet.add(id);
        return;
      }
      if (!visited.add(id)) return;
      final node = _byId[id];
      if (node == null) {
        hasMissing = true;
        unmet.add(id);
        return;
      }
      active.add(id);
      for (final dependencyId in node.prerequisiteIds) {
        final dependency = _byId[dependencyId];
        if (dependency == null) {
          hasMissing = true;
          unmet.add(dependencyId);
          continue;
        }
        if (dependency.mastery.clamp(0, 100) <
            dependency.masteryThreshold.clamp(0, 100)) {
          unmet.add(dependencyId);
        }
        inspect(dependencyId);
      }
      active.remove(id);
    }

    final target = _byId[conceptId]!;
    for (final dependencyId in target.prerequisiteIds) {
      final dependency = _byId[dependencyId];
      if (dependency == null) {
        hasMissing = true;
        unmet.add(dependencyId);
      } else {
        if (dependency.mastery.clamp(0, 100) <
            dependency.masteryThreshold.clamp(0, 100)) {
          unmet.add(dependencyId);
        }
        inspect(dependencyId);
      }
    }

    return PrerequisiteStatus(
      isReady: unmet.isEmpty && !hasCycle && !hasMissing,
      unmetConceptIds: List.unmodifiable(unmet),
      hasCycle: hasCycle,
      hasMissingConcept: hasMissing,
    );
  }
}
