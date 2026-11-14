# Implementation audit — Bac Pro

> Audit baseline: PR #9, branch `feat/next-gen-learning-intelligence`, HEAD `0b3dcd3993faa533bfbf8bf07ee4198ddb05825b` (2026-11-14).
> Scope note: this is an evidence-backed initial audit of the handoff priorities and connected question/learning path, not a certification that every repository file or device journey has been audited.

## Repository and CI baseline

- PR #9 is open, draft, targets `main`, and is not merged.
- Branch comparison reports 65 commits ahead and 0 behind `main`.
- Run #1207 (SHA `17844d01ef440bbe20e5b87e986b11c34b1ccfd9`) ended cancelled: Analyze and Flutter tests passed, server tests passed, Android build and E2E/Test Lab were cancelled.
- Run #1208 is associated with current HEAD `0b3dcd3993faa533bfbf8bf07ee4198ddb05825b`; server tests, Drift generation, formatting, Analyze, Flutter tests, APK build, and artifact upload passed. E2E was still running at the audit checkpoint; Firebase Test Lab was skipped. See [run #1208](https://github.com/hamoudeibrahim123-collab/Bac_pro/actions/runs/43634877080).
- Local Flutter execution and physical-device verification were not available in this connector session.

## Findings and evidence

| Priority | Requirement | Evidence | Status | Acceptance / next action |
|---|---|---|---|---|
| P0 | Backup restore must be atomic and preserve indexed curriculum | `lib/core/services/backup/backup_service.dart` validates before `_restore`, performs deletes/inserts in a Drift transaction, and converts missing PDF paths to `restored_text_only`; previous tests covered only `BackupPayloadValidator` | Partial; restore regression tests added in this batch | Test restored text/chunks remain searchable, invalid payload does not mutate data, and mid-transaction failure rolls back |
| P1 | Correct practice answers must update learning evidence | `lib/features/questions/questions_screen.dart` derived `isCorrect` from `_graded`; the grading callback runs while `_graded == false`, so it always sent `correct: false`. The self-assessment success action advanced without recording an outcome | Defect identified and fixed in this batch | Widget tests assert correct MCQ and self-assessed answers increase lesson mastery and do not create mistakes |
| P1 | Durable immutable history for every practice answer | `lib/database/app_database.dart` contains `ExamAttempts` and `ExamAttemptAnswers`, but no general practice-answer table. `MistakesActions.recordQuestionOutcome` updates lesson mastery and mistake/review rows; it does not persist successful and failed practice attempts as immutable evidence | Missing | Add a versioned attempt/evidence table with migration, repository, branch/lesson/concept tags, timestamps, response time, difficulty, hint/confidence fields, backup compatibility, and deterministic planner adapter |
| P1 | Prerequisite graph durability and scope | `lib/core/services/lesson_prerequisite_store.dart` stores branch relationships in SharedPreferences, not Drift. `BackupService` exports Drift tables only, so prerequisite edges are absent from JSON backup/restore. The store accepts arbitrary positive IDs; only the current editor filters candidates to the same subject. The planner graph nodes are `lesson:<id>`, not durable concept/skill entities | Partial; backup loss and service-boundary validation risks | Move relationships into a versioned database model with migration/FKs and backup coverage; validate existence and same-subject scope in the write path; retain cycle detection |
| P1 | Tutor model download consent and fallback | `SmartTutorScreen._ensureModel` calls `downloadRecommendedModel` whenever no local model is stored. `LocalLLMService` lists model sizes of 1.12 GB and 2.5 GB. `ai_engine_provider.dart` wires `LocalAIEngine` only; the tutor path has no remote fallback provider | Product risk / inconsistent with the no-forced-download behavior described in the earlier AI integration notes | Require explicit opt-in before downloading, show size/storage/network requirements, and either integrate authenticated remote fallback or provide a clear no-model path; test offline, low-storage, and cancellation cases |
| P1 | Arabic textbook OCR | `lib/core/services/ai/image_solution_service.dart` constructs ML Kit `TextRecognizer` with `TextRecognitionScript.latin` | Unsupported for Arabic | Evaluate an actually Arabic-capable Android OCR engine, license/model size/offline support, then measure printed Arabic and math accuracy on a representative corpus before enabling |
| P1 | Curriculum source provenance | `CurriculumChunks` stores document, page, chunk index and text; `CurriculumRetrievalService` returns document title/id and page | Partially implemented | Verify tutor output preserves source references end-to-end and refuses fabricated citations; add grounded-answer evaluation cases |
| P1 | Student data isolation and sync correctness | Branch-scoped providers filter local subjects/lessons/tasks/questions/mistakes by branch; this is local branch filtering, not evidence of server-side user ownership or conflict-safe sync | Not established by this code path | Audit API auth/authorization, owner scoping, idempotency, tombstones, retries, conflict policy, and cross-user tests |
| P1 | Schema migration compatibility | `AppDatabase.schemaVersion == 13`; migrations are conditional in `onUpgrade`; no migration test file was found in the inspected test paths | Unverified | Add migration tests from every supported schema snapshot and validate data preservation |
| P2 | Lesson context continuity | `LessonFocusScreen` navigates to general questions, reviews, mistakes and tasks routes without passing the current lesson ID | Partial | Add route query/filter contracts and tests so actions stay scoped to the focused lesson |
| P2 | Backup completeness | Backup exports all 16 current Drift tables; curriculum PDF binaries and SharedPreferences-based settings/prerequisite edges are not bundled, only document metadata and indexed chunks are restored | Explicit limitation | Add versioned backup sections for app preferences and attachments with size/integrity constraints, or document exactly what is excluded |
| P2 | Evidence quality | Practice screen calls `recordQuestionOutcome` without measured response time; mastery uses heuristics, not a calibrated probability model or FSRS | Partial / documented heuristic | Persist attempt duration and expose sample count/reliability separately from mastery |
| P2 | Audit documentation freshness | Root `ARCHITECTURE_AUDIT.md` is dated 2026-10-07 and still describes the knowledge graph and structured AI validation as missing; current branch has `ConceptPrerequisiteGraph`, `LessonPrerequisiteStore`, `AIOutputValidator`, and `LearningIntelligenceV2` | Stale | Replace status claims with current code evidence and retain historical context separately |

## Changes in this batch

1. Added a validated test entry point for decoded backup payloads and tests for missing-PDF text restoration, searchable chunk preservation, invalid-payload non-mutation, and transaction rollback after an injected SQLite insert failure.
2. Fixed MCQ grading to compare the selected option with the correct answer before setting the graded UI state.
3. Recorded correct self-assessed answers instead of silently skipping the learning update.
4. Added widget regressions for both correct-answer paths.

## Remaining work (ordered)

1. Run the new and existing backup/question tests on CI and resolve failures.
2. Implement immutable general practice-attempt evidence, migration tests, backup/restore support, and planner integration as one coherent data-layer phase.
3. Move prerequisite relationships out of SharedPreferences into durable, validated, backed-up storage.
4. Evaluate Arabic OCR engines empirically; do not claim Arabic support until a real corpus passes.
5. Audit tutor citation rendering, server-side ownership/authz, offline sync conflict behavior, and migration snapshots.
6. Complete route-context, accessibility/RTL, low-end-device performance, notification lifecycle, and release-artifact audits.

## Verification rules

- Do not infer CI success from an older SHA. Record checks against the exact current head.
- Do not claim local tests or physical-device checks were run unless executed.
- Keep PR #9 as draft; do not merge or publish without owner approval.
