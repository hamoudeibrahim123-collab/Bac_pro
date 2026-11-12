/// In-memory curriculum graph. Persistence is intentionally deferred until a
/// versioned Drift migration and import/restore strategy are ready.
class ConceptNode {
  const ConceptNode({
    required this.id,
    required this.title,
    required this.mastery,
    this.prerequisiteIds = const [],
    this.masteryThreshold = 70,
    this.scopeId,
  });

  final String id;
  final String title;
  final int mastery;
  final List<String> prerequisiteIds;
  final int masteryThreshold;
  final String? scopeId;
}

enum ConceptGraphIssueType {
  duplicateId,
  duplicatePrerequisite,
  selfPrerequisite,
  missingPrerequisite,
  crossScopePrerequisite,
  cycle,
}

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
    this.hasInvalidRelationship = false,
  });

  final bool isReady;
  final List<String> unmetConceptIds;
  final bool hasCycle;
  final bool hasMissingConcept;
  final bool hasInvalidRelationship;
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

  bool _crossesScope(ConceptNode from, ConceptNode to) =>
      from.scopeId != null &&
      to.scopeId != null &&
      from.scopeId != to.scopeId;

  List<ConceptGraphIssue> validate() {
    final issues = <ConceptGraphIssue>[];
    final seenIds = <String>{};

    for (final node in nodes) {
      if (!seenIds.add(node.id)) {
        issues.add(ConceptGraphIssue(
          ConceptGraphIssueType.duplicateId,
          node.id,
        ));
      }

      final seenEdges = <String>{};
      for (final prerequisiteId in node.prerequisiteIds) {
        if (!seenEdges.add(prerequisiteId)) {
          issues.add(ConceptGraphIssue(
            ConceptGraphIssueType.duplicatePrerequisite,
            node.id,
            relatedId: prerequisiteId,
          ));
        }
        if (prerequisiteId == node.id) {
          issues.add(ConceptGraphIssue(
            ConceptGraphIssueType.selfPrerequisite,
            node.id,
            relatedId: prerequisiteId,
          ));
          continue;
        }

        final dependency = _byId[prerequisiteId];
        if (dependency == null) {
          issues.add(ConceptGraphIssue(
            ConceptGraphIssueType.missingPrerequisite,
            node.id,
            relatedId: prerequisiteId,
          ));
        } else if (_crossesScope(node, dependency)) {
          issues.add(ConceptGraphIssue(
            ConceptGraphIssueType.crossScopePrerequisite,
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
        for (final dependencyId in node.prerequisiteIds) {
          if (_byId.containsKey(dependencyId)) visit(dependencyId);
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
    final target = _byId[conceptId];
    if (target == null) {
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
    var hasInvalidRelationship = false;

    void inspect(ConceptNode node) {
      if (active.contains(node.id)) {
        hasCycle = true;
        hasInvalidRelationship = true;
        unmet.add(node.id);
        return;
      }
      if (!visited.add(node.id)) return;

      active.add(node.id);
      final seenEdges = <String>{};
      for (final dependencyId in node.prerequisiteIds) {
        if (!seenEdges.add(dependencyId)) {
          hasInvalidRelationship = true;
          unmet.add(dependencyId);
        }
        if (dependencyId == node.id) {
          hasCycle = true;
          hasInvalidRelationship = true;
          unmet.add(dependencyId);
          continue;
        }

        final dependency = _byId[dependencyId];
        if (dependency == null) {
          hasMissing = true;
          unmet.add(dependencyId);
          continue;
        }
        if (_crossesScope(node, dependency)) {
          hasInvalidRelationship = true;
          unmet.add(dependencyId);
          continue;
        }
        if (dependency.mastery.clamp(0, 100) <
            dependency.masteryThreshold.clamp(0, 100)) {
          unmet.add(dependencyId);
        }
        inspect(dependency);
      }
      active.remove(node.id);
    }

    inspect(target);
    return PrerequisiteStatus(
      isReady: unmet.isEmpty &&
          !hasCycle &&
          !hasMissing &&
          !hasInvalidRelationship,
      unmetConceptIds: List.unmodifiable(unmet),
      hasCycle: hasCycle,
      hasMissingConcept: hasMissing,
      hasInvalidRelationship: hasInvalidRelationship,
    );
  }
}
