# Implementation audit — Bac Pro

> Audit baseline: PR #9, branch `feat/next-gen-learning-intelligence`, HEAD `703d7d208aac3076d4fc1e63d236b819549b7626` (2026-11-14).
> Scope note: this is an evidence-backed initial audit of the handoff priorities and connected question/learning path, not a certification that every repository file or device journey has been audited.

## Repository and CI baseline

- PR #9 is open, draft, targets `main`, and is not merged.
- Branch comparison reports 65 commits ahead and 0 behind `main`.
- Run #1207 (SHA `17844d01ef440bbe20e5b87e986b11c34b1ccfd9`) ended cancelled: Analyze and Flutter tests passed, server tests passed, Android build and E2E/Test Lab were cancelled.
- Run #1210 targets HEAD `703d7d208aac3076d4fc1e63d236b819549b7626`; server tests, Drift generation, formatting, Analyze, and Flutter tests passed; Android APK build was still running at the last checkpoint. See [run #1210](https://github.com/hamoudeibrahim123-collab/Bac_pro/actions/runs/43636500954).
- Local Flutter execution and physical-device verification were not available in this connector session.

## Findings and evidence

| Priority | Requirement | Evidence | Status | Acceptance / next action |
|---|---|---|---|---|
| P0 | Backup restore must be atomic and preserve indexed curriculum | `lib/core/services/backup/backup_service.dart` validates before `_restore`, performs deletes/inserts in a Drift transaction, and converts missing PDF paths to `restored_text_only`; previous tests covered only `BackupPayloadValidator` | Partial; restore regression tests added in this batch | Test restored text/chunks remain searchable, invalid payload does not mutate data, and mid-transaction failure rolls back |
| P1 | Correct practice answers must update learning evidence | `lib/features/questions/questions_screen.dart` derived `isCorrect` from `_graded`; the grading callback runs while `_graded == false`, so it always sent `correct: false`. The self-assessment success action advanced without recording an outcome | Defect identified and fixed in this batch | Widget tests assert correct MCQ and self-assessed answers increase lesson mastery and do not create mistakes |
| P1 | Durable history for every practice answer | Schema v14 adds `practice_attempts` with question/subject/lesson references, concept tag, source, response text, correctness, duration, difficulty, hints, confidence, error category, and timestamp. `MistakesActions.recordQuestionOutcome` writes the evidence in the same transaction as mastery/mistake updates. Backup export/restore and validation include the optional table for backward compatibility | Implemented in this batch; migration, repository, backup round-trip, and learning-memory tests added; awaiting CI on this exact commit | Verify v13→v14 upgrade against real legacy DB snapshots; add planner reason-code integration and concept-level tagging once a durable concept entity exists |
| P1 | Prerequisite graph durability and scope | `lib/core/services/lesson_prerequisite_store.dart` stores branch relationships in SharedPreferences, not Drift. `BackupService` exports Drift tables only, so prerequisite edges are absent from JSON backup/restore. The store accepts arbitrary positive IDs; only the current editor filters candidates to the same subject. The planner graph nodes are `lesson:<id>`, not durable concept/skill entities | Partial; backup loss and service-boundary validation risks | Move relationships into a versioned database model with migration/FKs and backup coverage; validate existence and same-subject scope in the write path; retain cycle detection |
| P1 | Tutor model download consent and fallback | `SmartTutorScreen._ensureModel` calls `downloadRecommendedModel` whenever no local model is stored. `LocalLLMService` lists model sizes of 1.12 GB and 2.5 GB. `ai_engine_provider.dart` wires `LocalAIEngine` only; the tutor path has no remote fallback provider | Product risk / inconsistent with the no-forced-download behavior described in the earlier AI integration notes | Require explicit opt-in before downloading, show size/storage/network requirements, and either integrate authenticated remote fallback or provide a clear no-model path; test offline, low-storage, and cancellation cases |
| P1 | Arabic textbook OCR | `lib/core/services/ai/image_solution_service.dart` constructs ML Kit `TextRecognizer` with `TextRecognitionScript.latin` | Unsupported for Arabic | Evaluate an actually Arabic-capable Android OCR engine, license/model size/offline support, then measure printed Arabic and math accuracy on a representative corpus before enabling |
| P1 | Curriculum source provenance | `CurriculumChunks` stores document, page, chunk index and text; `CurriculumRetrievalService` returns document title/id and page | Partially implemented | Verify tutor output preserves source references end-to-end and refuses fabricated citations; add grounded-answer evaluation cases |
| P1 | Student data isolation and sync correctness | Branch-scoped providers filter local subjects/lessons/tasks/questions/mistakes by branch; this is local branch filtering, not evidence of server-side user ownership or conflict-safe sync | Not established by this code path | Audit API auth/authorization, owner scoping, idempotency, tombstones, retries, conflict policy, and cross-user tests |
| P1 | Schema migration compatibility | `AppDatabase.schemaVersion == 14`; v13→v14 creates the practice evidence table and two query indexes. A migration test seeds `PRAGMA user_version = 13` and verifies the table/indexes | Partial; focused v13→v14 migration test added, broader supported-version snapshots remain unverified | Add fixtures for every supported historical version and assert pre-existing student rows survive each upgrade |
| P2 | Lesson context continuity | `LessonFocusScreen` navigates to general questions, reviews, mistakes and tasks routes without passing the current lesson ID | Partial | Add route query/filter contracts and tests so actions stay scoped to the focused lesson |
| P2 | Backup completeness | Backup exports all 16 current Drift tables; curriculum PDF binaries and SharedPreferences-based settings/prerequisite edges are not bundled, only document metadata and indexed chunks are restored | Explicit limitation | Add versioned backup sections for app preferences and attachments with size/integrity constraints, or document exactly what is excluded |
| P2 | Evidence quality | Practice screen now records elapsed seconds; diagnostic and smart-exam paths label their evidence source. Student tutor memory aggregates practice accuracy and mean response time for the supplied branch lesson set. Mastery remains heuristic, not calibrated probability or FSRS | Partial; sample evidence and timing persist; confidence/hints are supported by the repository API but not yet collected by every UI flow | Expose evidence count/reliability separately from mastery and use attempt history in planner explanations without overstating confidence |
| P2 | Audit documentation freshness | Root `ARCHITECTURE_AUDIT.md` is dated 2026-10-07 and still describes the knowledge graph and structured AI validation as missing; current branch has `ConceptPrerequisiteGraph`, `LessonPrerequisiteStore`, `AIOutputValidator`, and `LearningIntelligenceV2` | Stale | Replace status claims with current code evidence and retain historical context separately |

## Changes in the previous batch

1. Fixed MCQ grading and self-assessed correct-answer recording; added widget regressions.
2. Added restore regressions for missing-PDF text recovery, searchability, invalid payload non-mutation, and transaction rollback.

## Changes in the current data-foundation batch (pending CI)

1. Bumped Drift schema to v14 and added indexed `practice_attempts` storage with SQLite integrity constraints and v13→v14 migration.
2. Persisted every practice/diagnostic/smart-exam outcome atomically with the existing mastery and mistake/review updates.
3. Captured practice response duration and added source attribution for diagnostic and smart-exam attempts.
4. Added validated backward-compatible backup export/restore for practice evidence.
5. Added tests for immutable attempt history, invalid metadata, migration, backup round-trip, and tutor learning-memory aggregation.

## Remaining work (ordered)

1. Run the new data-foundation tests on CI and resolve failures on the exact SHA.
2. Move prerequisite relationships out of SharedPreferences into durable, validated, backed-up storage.
4. Evaluate Arabic OCR engines empirically; do not claim Arabic support until a real corpus passes.
5. Audit tutor citation rendering, server-side ownership/authz, offline sync conflict behavior, and migration snapshots.
6. Complete route-context, accessibility/RTL, low-end-device performance, notification lifecycle, and release-artifact audits.

## Verification rules

- Do not infer CI success from an older SHA. Record checks against the exact current head.
- Do not claim local tests or physical-device checks were run unless executed.
- Keep PR #9 as draft; do not merge or publish without owner approval.
