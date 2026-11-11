# Learning Intelligence V2

## Purpose

This module introduces a new, isolated domain layer for richer learning evidence and explainable study planning. The existing `AdaptiveStudyEngine` now adapts its current Drift models into this domain planner while preserving its public API and current screens. This first integration does not change the persisted schema.

## Mastery estimate

`LearningIntelligenceEngine.estimateMastery` consumes retrieval attempts, then considers:

- Recency-weighted correctness (older evidence has less influence).
- Question difficulty.
- Recent five-attempt accuracy.
- Optional confidence calibration (confidence is compared with correctness, not treated as truth).
- Hint use (hint-assisted success has lower evidential weight).
- Retention decay since the latest attempt.
- Reliability based on evidence volume and freshness.

The returned score is a transparent heuristic index from 0 to 100, not a statistically calibrated probability of exam success. Reliability is reported separately so a high score from one attempt is not mistaken for strong evidence.

## Adaptive plan ranking

`AdaptivePlanEngine` ranks concepts using a centralized, deterministic score that combines mastery gap, recent error rate, due reviews, exam proximity, and prerequisite readiness. It applies a strict time budget and provides an Arabic explanation for each recommendation.

The weights are initial product heuristics. They must be evaluated against real student outcomes before being tuned or described as predictive.

## Study load

`StudyLoadAnalyzer` compares the last seven days of recorded focus time with the student's declared daily capacity. It can suggest a break when the observed average exceeds capacity by 20%. This is a study-planning signal only; it does not diagnose stress, burnout, or a health condition.

## Current limitation

This is the first integrated domain foundation. Phase 2 must add a concept graph and persisted attempt history through safe Drift migrations. Phase 3 should enrich the planner with concept-level evidence and feedback capture, then expose explanations and recovery actions in the UI.


## Prerequisite graph foundation

`ConceptPrerequisiteGraph` is an in-memory curriculum layer. It checks transitive prerequisites against each node's mastery threshold and fails closed when a prerequisite is missing or a cycle exists. Validation also reports duplicate concept IDs. This layer deliberately does not persist curriculum data yet; the next step is to map a stable curriculum identifier strategy and Drift migration/restore behavior before adding tables.
