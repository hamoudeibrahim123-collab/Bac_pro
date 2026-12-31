# Bac Pro — Engineering Execution Charter

## Mission

Turn Bac Pro into one coherent, dependable, Arabic-first baccalaureate learning environment—not a collection of disconnected screens. Work incrementally on the development branch, preserve user data, and prove every claim with executable tests and observable behavior.

## Non-negotiable operating rules

1. Work only on `feat/next-gen-learning-intelligence` unless the project owner explicitly authorizes another branch. Never modify `main`, merge a PR, publish a release, or weaken branch protections without explicit approval.
2. Before every change, inspect the current branch HEAD, relevant source, schema, call sites, tests, and workflow. Never rely on stale SHAs or assumptions.
3. Prefer small, reviewable, logically grouped commits. Every feature must be connected end-to-end: domain model → persistence → service/use case → state management → UI → analytics/notifications where relevant → tests → documentation.
4. No fake completeness: do not use placeholder flows, hard-coded demo metrics, silent fallbacks, TODO-only implementations, or UI-only features presented as working functionality.
5. Preserve backward compatibility and student data. All schema changes require forward migrations and migration tests from supported old versions. Destructive reset is forbidden except inside isolated test databases.
6. Validate inputs at boundaries, handle errors explicitly, expose actionable Arabic error states, and avoid logging private student content or credentials.
7. Keep offline-first behavior. Sync must be idempotent, conflict-aware, retry-safe, and never silently overwrite newer student work.
8. Support Arabic RTL, Arabic numerals where appropriate, accessible contrast and text scaling, small Android screens, light/dark themes, and low-memory/low-end devices.
9. Never claim a test, build, device check, OCR quality, security property, or artifact exists unless its result is directly verified. Distinguish static inspection, unit tests, CI, emulator/device testing, and production evidence.
10. If a capability depends on an external model, API key, network, or device hardware, define a graceful offline path and communicate the dependency in-product.

## Product north star: one connected learning loop

Every student activity should feed the same learning record and influence the next best action:

**Curriculum → diagnostic assessment → concept mastery model → personalized plan → lesson/study session → practice/exam → answer evidence and error analysis → spaced review → progress/readiness forecast → plan recalibration.**

A student must be able to move through this loop without losing context. Deep links and navigation should carry subject, lesson, concept, attempt, and source references. The dashboard should surface the next meaningful action, not merely shortcuts to unrelated modules.

## Required product capabilities and acceptance criteria

### A. Student identity, profile, and preferences
- Persist branch/track, subjects, exam date, available daily/weekly study time, preferred study days, language, numeral preference, theme, accessibility settings, and notification preferences.
- Validate branch/subject compatibility and provide a guided first-run setup.
- Ensure data is scoped to the active profile and branch.

### B. Curriculum and concept graph
- Model curriculum versions, subjects, units, lessons, learning objectives, concepts, skills, prerequisites, and source references as durable data.
- Validate duplicate IDs/edges, self-links, missing links, cross-subject links, and cycles.
- Provide safe import, review, correction, and versioning of curriculum data.
- Retain page/section provenance for every imported content chunk and AI-supported answer.

### C. Durable learning evidence
- Persist each answer attempt with question/item ID, subject, lesson, concept/skill tags, timestamp, correctness, response, duration, difficulty, hint usage, confidence, and error category where available.
- Keep immutable attempt history; corrections create new evidence rather than rewriting history.
- Record study sessions, completion, review outcomes, and exam attempts with stable IDs and timestamps.
- Support analytics rebuild from source evidence and test deterministic results.

### D. Mastery and adaptive intelligence
- Use an explainable, calibrated mastery model that accounts for recency, evidence count, item difficulty, hints, confidence, and uncertainty.
- Do not claim mastery from insufficient evidence. Display confidence/coverage separately from mastery.
- Recommend actions with reason codes and evidence references.
- Exclude invalid prerequisite graphs and prevent recommendations that contradict unmet prerequisites.
- Recalculate mastery and plans deterministically after new evidence; test edge cases and time boundaries.

### E. Planning and recovery
- Build daily and weekly plans using student availability, exam date, priorities, prerequisite order, review due dates, workload limits, and rest.
- Replan after missed sessions without dumping all missed work into one day.
- Explain what was moved, why, and what can safely be deferred.
- Let students edit plans; preserve manual choices unless explicitly superseded.
- Track planned vs completed effort and forecast workload.

### F. Practice, exams, and error remediation
- Support practice by concept, lesson, unit, subject, difficulty, and exam blueprint.
- Build timed exam simulations with deterministic scoring, rubric/version metadata, review of answers, and item provenance.
- Maintain an error notebook with categories, root-cause hypotheses, remediation actions, and retest evidence.
- Ensure answer keys and grading rules are validated; no fabricated correct answers.

### G. Spaced retrieval
- Use a documented, tested scheduling algorithm (evaluate FSRS or a simpler evidence-based model before selecting).
- Schedule from actual recall outcomes, confidence, difficulty, and elapsed time.
- Support due/overdue queues, rescheduling, leech detection, and review workload caps.
- Test timezone, daylight-saving, missed-review, and clock-change behavior.

### H. AI tutor and curriculum-grounded answers
- Use retrieval grounded in the student's imported/verified curriculum and show citations to page/section/chunk.
- Separate retrieved facts from model-generated explanations; never fabricate citations.
- Validate structured output with typed schemas and semantic constraints, not JSON syntax alone.
- Defend against prompt injection in imported documents and user content; retrieved content is data, never instruction.
- Provide uncertainty and ask clarifying questions when context is insufficient.
- Store conversation history with user control and privacy boundaries.
- Evaluate answer quality against a curated Arabic curriculum benchmark; maintain a non-AI fallback for core study flows.

### I. Arabic OCR and mathematical content
- Verify language/script support before enabling OCR. Latin-only recognition is not acceptable for Arabic textbook workflows.
- Support Arabic printed text and assess handwritten text separately; do not promise handwriting support without measured results.
- Preserve math symbols, fractions, superscripts, diagrams, and mixed Arabic/Latin notation.
- Show editable OCR output for student confirmation before solving or indexing.
- Add a representative test corpus and report character/word accuracy by content type.

### J. Backup, restore, files, and offline safety
- Validate backup schema/version, integrity, size limits, relationships, and file references before modifying local data.
- Restore atomically; failed validation or insertion must leave the existing database untouched.
- Include attachments or explicitly report missing attachments and recovery options.
- Test round trips, corrupt files, older versions, partial files, duplicate IDs, and low storage.
- Make all essential learning flows usable offline; queue sync safely.

### K. Sync, privacy, and security
- Define data ownership, authentication/session lifecycle, authorization per profile, and least-privilege server access.
- Use TLS and secure secret storage; never embed private API keys in the client.
- Apply server-side authorization to every user-owned record and test cross-user isolation.
- Define conflict resolution, retries, tombstones, and offline edits; sync must be idempotent.
- Provide export/delete controls and transparent privacy/retention behavior.
- Run dependency, static security, and secret scans; document threat model and known limitations.

### L. Notifications, focus, wellbeing, and accessibility
- Make reminders contextual (due reviews, plan start, upcoming exam) and fully configurable.
- Respect quiet hours, timezone, permission denial, and duplicate scheduling.
- Support focus sessions with reliable lifecycle handling and recovery after app restart.
- Avoid shame-based messaging; provide workload recovery and break suggestions.
- Validate screen readers, semantics, text scaling, touch targets, contrast, and RTL layouts.

### M. Integrated UX and design system
- Establish one navigation model and consistent route contracts.
- Dashboard prioritizes next action, upcoming deadlines, mastery risks, and progress evidence.
- Use shared components, typography, spacing, color tokens, loading/error/empty states, and responsive layouts.
- Preserve context across flows and provide clear back navigation.
- Test real user journeys, not only widget construction.

### N. Observability, performance, and release
- Add structured, privacy-safe diagnostics and crash reporting strategy.
- Measure cold start, screen transitions, database query latency, memory use, and large curriculum import performance.
- Add pagination/indexes and background processing where justified by profiling.
- CI must run formatting, analysis, unit/widget/integration tests, migration tests, server tests, security checks, and signed Android builds where secrets are configured.
- Verify APK/AAB signatures and checksums; ensure artifacts are downloadable and retained. Storage quota failures must be visible and resolved, not hidden.
- Complete a real Android device/emulator smoke test across supported API levels and screen sizes before release claims.

## Execution sequence

1. **Baseline and gap inventory:** map every route, screen, service, table, workflow, external dependency, feature flag, and test. Produce a traceable matrix of requirement → implementation → test → evidence.
2. **Data foundation:** durable attempt/evidence model, concept graph persistence, migrations, profile/branch scoping, and backup compatibility.
3. **Connected learning loop:** mastery updates, adaptive plan, practice/exam evidence, error remediation, and spaced retrieval end-to-end.
4. **Content intelligence:** Arabic OCR, curriculum ingestion/retrieval provenance, grounded tutor, semantic validation, and benchmark tests.
5. **Reliability:** backup/restore, offline/sync, security/privacy, notifications, error recovery, and performance.
6. **Integrated experience:** unify dashboard/navigation, complete all journeys, RTL/accessibility, responsive UI, visual regression and device tests.
7. **Release readiness:** CI green on exact HEAD, signed artifacts downloadable, device verification, documentation, known limitations, and release checklist.

## Definition of done for every task

- Acceptance criteria written before implementation.
- Tests cover happy path, boundary cases, invalid input, persistence/restart, offline/error behavior, and regression.
- Existing supported data migrates without loss.
- UI states (loading, empty, error, success) are implemented and accessible.
- Arabic/RTL and theme behavior are checked where applicable.
- No new analyzer warnings or unreviewed dependency/security regressions.
- Relevant CI jobs pass on the exact commit being reported.
- Code, tests, docs, and PR description agree.
- Report exact files/commits, checks run, outcomes, limitations, and next blockers.

## Final delivery standard

Do not call the product complete merely because a roadmap was written or CI is green. Completion requires every required journey to work end-to-end, evidence to persist correctly, offline and recovery paths to be safe, the UI to be coherent, and release artifacts/device checks to be verified. Maintain a living gap matrix until every requirement is either accepted with evidence or explicitly documented as a limitation.
