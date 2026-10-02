# Bac Pro Engineering Workflows

These workflows operationalize the canonical engineering operating system.

## Universal workflow

UNDERSTAND → DESIGN → VERIFY → IMPLEMENT → REVIEW → TEST → VALIDATE → DOCUMENT → DELIVER

### Understand
Inspect branch/status, recent commits, relevant PRs, repository structure, applicable instructions, callers, contracts, persistence, configuration, dependencies, and existing tests.

### Design
Identify root cause, owner layer, blast radius, compatibility impact, failure modes, and smallest correct change.

### Verify assumptions
Use source, tests, schema, history, CI, and runtime evidence. Mark unresolved assumptions UNKNOWN.

### Implement
Make focused changes in the owning layer. Reuse existing abstractions. Add guardrails for important invariants.

### Review
Read the complete diff. Perform adversarial review for security, integrity, races, partial failure, performance, compatibility, and observability.

### Test
Run the narrowest relevant tests first, then broaden according to blast radius.

### Validate
For production-sensitive changes validate the latest commit in CI and, where relevant, migrations, Docker/runtime, backup/restore, and release artifacts.

### Deliver
Record exact evidence, unverified areas, risks, migrations/config changes, compatibility impact, rollback/recovery, and next priority.

## Feature workflow

Trace the complete contract and data flow before changing code. Implement behavior, failure handling, regression tests, and observability together.

## Bug workflow

Reproduce → root cause → minimal fix → regression test → guardrail → adversarial review → validation.

## Migration workflow

Inspect current schema and existing migration history → design upgrade/downgrade compatibility → implement migration → test against representative state → run CI migration smoke → validate application runtime.

## Security workflow

Identify trust boundaries → enumerate abuse cases → trace exploitability across layers → implement defense in the owning layer → add regression/security tests → adversarial review.

## Performance workflow

Measure or inspect query/profile evidence → identify bottleneck → choose bounded/indexed/incremental solution → benchmark or inspect query plan → verify no correctness regression.

## Incident/failure workflow

Detect → contain → preserve evidence → determine impact → protect data → recover → verify integrity → add regression coverage → add guardrail → document runbook.

## Release workflow

Build → test → migrate → package/sign → install/runtime smoke → health/readiness → critical journey → rollback/recovery evidence → release gate.

## Autonomy boundary

Proceed without asking for routine engineering approval. Ask only when the next step requires a destructive, irreversible, product/business, credential, or breaking-contract decision.
