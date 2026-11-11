# Bac Pro — Next-Generation Improvement Roadmap

## Working rules

- All work happens on `feat/next-gen-learning-intelligence`; `main` is protected from direct edits.
- Preserve existing features and local-first behavior.
- Every behavior change must have regression tests.
- Do not label heuristics as validated research models. Record assumptions and calibrate against real outcomes before claiming predictive accuracy.
- Existing pull requests #7 (production hardening) and #8 (Android release signing) remain independent and must not be overwritten.

## Baseline findings

- Flutter + Riverpod + Drift, with FastAPI/PostgreSQL for optional account and remote services.
- The app currently has 16 Drift tables and an existing closed learning loop: lessons, questions, mistakes, reviews, sessions, and exam attempts.
- The current adaptive planner uses fixed weights and aggregates lesson mastery as an arithmetic mean. It has no explicit prerequisite graph or fatigue/load signal.
- The mastery update and review interval logic are compact heuristics; they are useful baselines but should not be represented as FSRS or a calibrated probability model.
- The current code in `lib/app/app.dart` already invokes `AppTheme.light()` and `AppTheme.dark()`; the older `analyze.txt` report is stale for those two reported type errors.
- Existing CI runs formatting, analysis, Flutter tests, server tests, E2E, and release packaging when signing secrets are configured.

## Brand identity alignment

- Use the supplied mountain, graduation-cap, and telescope artwork as the visual source of truth for the external launcher icon.
- Keep the internal interface visually related through deep navy foundations, warm gold highlights, cool glacier-blue supporting tones, and calm off-white surfaces.
- Use gold for meaningful emphasis and progress, not as a dominant fill on every component; preserve readable contrast in light and dark modes.
- Keep the logo itself distinctive and avoid repeating the full mark in every screen. Internal screens should echo its palette, geometry, and educational/outlook motifs with restraint.
- [x] Align shared Material 3 theme tokens with the navy-and-gold brand palette.
- [x] Reuse the supplied artwork in a shared Flutter brand-mark component on onboarding, dashboard, and sign-in entry points.
- [ ] Replace Android launcher assets with density-appropriate exports of the supplied source artwork and verify adaptive/legacy launcher rendering on device.
- [ ] Audit onboarding, dashboard, study, exam, and settings screens for consistent spacing, hierarchy, contrast, and brand accents; onboarding, dashboard, and sign-in entry points now use the shared supplied mark.

## Phased delivery

### Phase 1 — Learning intelligence foundation
- Add evidence-based concept mastery estimates with recency, difficulty, hint use, confidence calibration, retention, and reliability.
- Add an explainable plan ranker with prerequisite readiness, review pressure, recent error rate, exam proximity, and a strict time budget.
- Add a study-load indicator based only on observed study sessions and the student's declared daily capacity.
- [x] Adapt the planner to rank individual lessons using lesson-linked mistakes, due reviews, tasks, recent study sessions, diagnostics, and subject exam performance while preserving its existing API.
- [x] Feed prerequisite graph readiness into lesson ranking, prioritize weak prerequisite concepts, and expose unmet prerequisite lesson IDs in daily-plan explanations.
- [x] Surface the seven-day study-load signal on the daily-plan screen without silently changing the student's chosen time budget.
- Add deterministic unit tests for empty evidence, stale evidence, hints, prerequisites, ranking, and budget constraints.

### Phase 2 — Persisted learning graph and history
- [x] Add an in-memory prerequisite graph with transitive mastery checks, missing-edge detection, duplicate-ID checks, and cycle detection.
- [ ] Design versioned Drift migrations for concepts, prerequisite edges, question-attempt evidence, and mastery snapshots.
- Keep imported curriculum metadata separate from student-specific progress.
- Add repository and use-case boundaries; do not let widgets mutate domain state directly.
- Add migration, rollback/restore, and data-integrity tests.

### Phase 3 — Adaptive planner integration
- Replace duplicated scoring paths with one planner application service.
- Build daily and weekly plans with explanations, realistic breaks, and recovery after missed days.
- Add feedback capture: accepted, skipped, completed, too easy, too hard.
- Calibrate weights from observed outcomes; keep deterministic fallbacks.

### Phase 4 — Curriculum and AI reliability
- Improve curriculum retrieval, chunk metadata, ranking, citations, and source validation.
- Persist conversation memory locally with user controls.
- Validate generated questions, answers, and flashcards against strict schemas and curriculum evidence.
- Defend against prompt injection in retrieved documents and external sources.

### Phase 5 — Exam intelligence and advanced coaching
- Track per-question time, confidence, topic, and error cause.
- Add readiness by subject and concept, with uncertainty and clear explanations.
- Add weakness coach, microlearning, confidence calibration, and study-load recovery.

### Phase 6 — Production quality
- Complete offline/sync conflict tests and backup integrity checks.
- Add performance budgets and low-end Android profiling.
- Review security, accessibility, RTL, and localization.
- Validate Android release and server deployment end-to-end.

## CI and signing notes

- The Flutter CI workflow materializes `android/key.properties` from the configured GitHub Actions signing secrets at runtime; no keystore or signing passwords are committed to the repository.
- A release APK/AAB is considered validated only when the signed build and signature verification steps both pass.

## Acceptance gates

A phase is complete only when its tests pass, docs are updated, no placeholder is presented as working functionality, and the change is reviewed against existing behavior. Do not merge this branch until CI passes and the owner reviews the pull request.
