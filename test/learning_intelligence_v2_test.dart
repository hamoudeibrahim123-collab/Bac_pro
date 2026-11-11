import 'package:flutter_test/flutter_test.dart';
import 'package:bac_pro/core/services/study_intelligence/concept_prerequisite_graph.dart';
import 'package:bac_pro/core/services/study_intelligence/learning_intelligence_v2.dart';

void main() {
  group('LearningIntelligenceEngine', () {
    test('empty evidence has zero mastery and zero reliability', () {
      final result = LearningIntelligenceEngine.estimateMastery(
        const ConceptLearningEvidence(conceptId: 'limits', attempts: []),
        now: DateTime(2026, 10, 1),
      );
      expect(result.score, 0);
      expect(result.reliability, 0);
      expect(result.sampleCount, 0);
      expect(result.confidenceCalibration, isNull);
    });

    test('repeated recent correct retrieval yields stronger mastery', () {
      final now = DateTime(2026, 10, 1);
      final result = LearningIntelligenceEngine.estimateMastery(
        ConceptLearningEvidence(
          conceptId: 'limits',
          attempts: [
            for (var i = 0; i < 8; i++)
              LearningAttemptEvidence(
                occurredAt: now.subtract(Duration(days: i)),
                isCorrect: true,
                difficulty: 4,
                confidence: 85,
              ),
          ],
        ),
        now: now,
      );
      expect(result.score, greaterThan(70));
      expect(result.reliability, greaterThan(50));
      expect(result.recentAccuracy, 100);
      expect(result.confidenceCalibration, greaterThan(80));
    });

    test('old evidence loses retention compared with recent evidence', () {
      final now = DateTime(2026, 10, 1);
      final recent = LearningIntelligenceEngine.estimateMastery(
        ConceptLearningEvidence(
          conceptId: 'algebra',
          attempts: [
            LearningAttemptEvidence(
              occurredAt: now.subtract(const Duration(days: 1)),
              isCorrect: true,
              difficulty: 3,
            ),
          ],
        ),
        now: now,
      );
      final old = LearningIntelligenceEngine.estimateMastery(
        ConceptLearningEvidence(
          conceptId: 'algebra',
          attempts: [
            LearningAttemptEvidence(
              occurredAt: now.subtract(const Duration(days: 60)),
              isCorrect: true,
              difficulty: 3,
            ),
          ],
        ),
        now: now,
      );
      expect(recent.retention, greaterThan(old.retention));
    });

    test('hint-assisted answers do not count as full-strength evidence', () {
      final now = DateTime(2026, 10, 1);
      final independent = LearningIntelligenceEngine.estimateMastery(
        ConceptLearningEvidence(
          conceptId: 'geometry',
          attempts: [
            LearningAttemptEvidence(
              occurredAt: now,
              isCorrect: true,
              difficulty: 3,
            ),
          ],
        ),
        now: now,
      );
      final hinted = LearningIntelligenceEngine.estimateMastery(
        ConceptLearningEvidence(
          conceptId: 'geometry',
          attempts: [
            LearningAttemptEvidence(
              occurredAt: now,
              isCorrect: true,
              difficulty: 3,
              usedHint: true,
            ),
          ],
        ),
        now: now,
      );
      expect(hinted.score, lessThan(independent.score));
    });
  });

  group('AdaptivePlanEngine', () {
    test('respects available time and ranks high-risk concepts first', () {
      final result = AdaptivePlanEngine.build(
        availableMinutes: 35,
        concepts: const [
          StudyPrioritySignals(
            conceptId: 'strong',
            title: 'مفهوم متقن',
            mastery: 90,
            targetMastery: 85,
            estimatedMinutes: 20,
          ),
          StudyPrioritySignals(
            conceptId: 'weak',
            title: 'مفهوم ضعيف',
            mastery: 25,
            targetMastery: 85,
            recentErrorRate: 0.7,
            dueReviews: 3,
            daysUntilExam: 5,
            estimatedMinutes: 30,
          ),
        ],
      );
      expect(result, isNotEmpty);
      expect(result.first.conceptId, 'weak');
      expect(
        result.fold<int>(0, (sum, item) => sum + item.minutes),
        lessThanOrEqualTo(35),
      );
    });

    test('prerequisite gaps are explicitly prioritized and explained', () {
      final result = AdaptivePlanEngine.build(
        availableMinutes: 20,
        concepts: const [
          StudyPrioritySignals(
            conceptId: 'advanced',
            title: 'موضوع متقدم',
            mastery: 20,
            targetMastery: 80,
            prerequisitesReady: false,
          ),
        ],
      );
      expect(result.single.action, StudyAction.prerequisiteReview);
      expect(result.single.reason, contains('المتطلبات السابقة'));
    });

    test('returns no tasks when the budget is too small', () {
      expect(
        AdaptivePlanEngine.build(
          availableMinutes: 9,
          concepts: const [
            StudyPrioritySignals(
              conceptId: 'x',
              title: 'X',
              mastery: 0,
              targetMastery: 100,
            ),
          ],
        ),
        isEmpty,
      );
    });
  });

  test('study load analyzer flags sustained load above stated capacity', () {
    final now = DateTime(2026, 10, 1);
    final snapshot = StudyLoadAnalyzer.analyze(
      dailyCapacityMinutes: 60,
      now: now,
      sessions: [
        for (var i = 0; i < 7; i++)
          (
            startedAt: now.subtract(Duration(days: i)),
            durationMinutes: 100,
          ),
      ],
    );
    expect(snapshot.minutesLastSevenDays, 700);
    expect(snapshot.suggestBreak, isTrue);
    expect(snapshot.loadRatio, greaterThan(1.2));
  });

  group('ConceptPrerequisiteGraph', () {
    test('requires every transitive prerequisite to meet its threshold', () {
      final graph = ConceptPrerequisiteGraph(const [
        ConceptNode(id: 'basics', title: 'الأساسيات', mastery: 60),
        ConceptNode(
          id: 'equations',
          title: 'المعادلات',
          mastery: 90,
          prerequisiteIds: ['basics'],
        ),
        ConceptNode(
          id: 'functions',
          title: 'الدوال',
          mastery: 10,
          prerequisiteIds: ['equations'],
        ),
      ]);

      final status = graph.statusFor('functions');
      expect(status.isReady, isFalse);
      expect(status.unmetConceptIds, contains('basics'));
      expect(status.hasCycle, isFalse);
      expect(status.hasMissingConcept, isFalse);
    });

    test('reports missing prerequisites and cycles without claiming readiness', () {
      final graph = ConceptPrerequisiteGraph(const [
        ConceptNode(
          id: 'a',
          title: 'A',
          mastery: 100,
          prerequisiteIds: ['b', 'missing'],
        ),
        ConceptNode(
          id: 'b',
          title: 'B',
          mastery: 100,
          prerequisiteIds: ['a'],
        ),
      ]);

      final status = graph.statusFor('a');
      expect(status.isReady, isFalse);
      expect(status.hasCycle, isTrue);
      expect(status.hasMissingConcept, isTrue);
      final issueTypes = graph.validate().map((issue) => issue.type);
      expect(issueTypes, contains(ConceptGraphIssueType.cycle));
      expect(issueTypes, contains(ConceptGraphIssueType.missingPrerequisite));
    });

    test('accepts ready prerequisites and rejects unknown concept IDs', () {
      final graph = ConceptPrerequisiteGraph(const [
        ConceptNode(id: 'intro', title: 'مقدمة', mastery: 100),
        ConceptNode(
          id: 'next',
          title: 'التالي',
          mastery: 0,
          prerequisiteIds: ['intro'],
        ),
      ]);

      expect(graph.statusFor('next').isReady, isTrue);
      expect(graph.statusFor('unknown').hasMissingConcept, isTrue);
    });

    test('detects duplicate concept identifiers', () {
      final graph = ConceptPrerequisiteGraph(const [
        ConceptNode(id: 'same', title: 'الأول', mastery: 80),
        ConceptNode(id: 'same', title: 'الثاني', mastery: 80),
      ]);
      expect(
        graph.validate().any(
          (issue) => issue.type == ConceptGraphIssueType.duplicateId,
        ),
        isTrue,
      );
    });
  });

}
