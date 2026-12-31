# Educational Engine Review — Bac_pro

## Observed logic

- `AdaptiveStudyEngine` combines mastery gap, mistakes, due reviews, tasks, exam pressure, exam accuracy, study history, and diagnostic score into a weighted priority score.
- `AdaptiveMasteryEngine` updates mastery using correctness and question difficulty, with a response-time penalty.
- `SpacedReviewScheduler` uses mastery and consecutive-correct count to calculate an interval.
- Student memory derives aggregate counts from lessons, mistakes, and exam attempts.

## Confirmed concern

### Due-review double counting
In `adaptive_study_engine.dart`, `dueMistakes` counts due open mistakes and `dueReviews` separately counts due review records linked to mistakes. The candidate stores their sum as `dueReviews`. When both represent the same learning obligation, priority and recommended time are inflated.

**Recommendation:** define whether the review table or mistake state is canonical; deduplicate by mistake/review identity; test overlapping and non-overlapping cases.

## Model validity concerns

- The mastery delta is a heuristic, not a statistically validated probability of mastery.
- Confidence is calculated from mastery rather than observed calibration.
- The scheduler is a simple interval heuristic, not a validated FSRS implementation.
- Static weights and thresholds need evaluation against longitudinal student outcomes.
- Prerequisite-aware knowledge graph behavior was not established by this source inspection.

## Required tests

- Bounds, monotonicity, repeated success/failure, difficulty effects, response-time edge cases.
- Review deduplication and time-zone/day-boundary behavior.
- Plan budget invariants and deterministic output for fixed inputs.
- Historical backtesting comparing predicted mastery/readiness with subsequent exam performance.

## Status

Source review only. No learning-outcome dataset or educational expert validation was available.
