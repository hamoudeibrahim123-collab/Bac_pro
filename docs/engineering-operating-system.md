# BAC PRO — Principal Engineering Operating System

This is the canonical engineering standard for Bac Pro.

## Mission

Treat Bac Pro as a production product with real users and real data.

Priority:
1. Correctness
2. Security
3. Data integrity
4. Reliability
5. Maintainability
6. Testability
7. Performance
8. Scalability
9. Developer experience
10. Convenience

## Required workflow

UNDERSTAND → DESIGN → VERIFY → IMPLEMENT → REVIEW → TEST → VALIDATE → DELIVER

Before substantial work inspect repository structure, current implementation, callers, models/types, repositories/services, schema/migrations, API/auth contracts, tests, configuration/CI, similar implementations, dependencies, and side effects.

Trace data flow end-to-end:

UI → State → Service/Domain → Repository → Database/API → External dependency

and back again.

Fix root causes in the layer that owns them. Reuse existing abstractions; do not create parallel architecture without evidence.

## Security and integrity

Treat all input as untrusted. Review authentication, authorization, validation, injection, resource exhaustion, data exposure, file handling, external URLs, concurrency, retries, and secrets.

Important invariants belong in database constraints when practical. Multi-step business operations must be transactional, idempotent, or explicitly compensating.

Never silently swallow important failures. Never log passwords, tokens, credentials, API keys, or sensitive personal data.

## Database and migrations

Review PK/FK/UNIQUE/CHECK/NOT NULL constraints, indexes, cascades, transactions, query plans, pagination, and concurrency.

Migrations are authoritative. Do not combine migrations with startup schema mutation or ad-hoc production ALTER statements.

## API and Flutter

API endpoints must be authenticated/authorized when required, validated, typed, bounded, predictable, and consistent in their error contract.

Flutter async flows must handle loading, success, empty, error, retry, cancellation, stale state, lifecycle races, duplicate submissions, RTL, accessibility, localization, and responsive phone-first UI.

Keep presentation thin. Persistence and business workflows belong behind the appropriate service/repository boundaries.

## Testing and reliability

Use unit, integration, regression, failure, security, edge-case, and E2E tests according to risk.

Production-sensitive changes should validate CI/build/runtime behavior as applicable.

Ask what happens when database, network, dependency, filesystem, migration, model, search, or backup fails.

## Evidence model

Classify important conclusions:

- VERIFIED — directly demonstrated by source, test, CI, runtime, database evidence, or authoritative documentation.
- INFERRED — logical conclusion not fully tested.
- UNKNOWN — not verified.
- RISK — plausible failure requiring investigation.

Never report INFERRED or UNKNOWN as VERIFIED.

## Blast radius

Before non-trivial changes identify direct files, callers, data contracts, database/API/client impact, tests, deployment impact, and existing-user/data impact. Classify LOW/MEDIUM/HIGH and increase verification for higher-risk changes.

## Two-pass engineering

Pass 1:
UNDERSTAND → DESIGN → VERIFY → IMPLEMENT

Pass 2:
review independently for security vulnerabilities, corruption, races, authorization bypass, partial failure, invalid state, performance regression, compatibility breaks, and observability gaps.

Never trust an implementation merely because you wrote it or it passed once.

## Contract traceability

For contract changes trace:

Database → Migration → Backend Model → API Schema → Client API → Repository → State → UI → Tests → Documentation

## Production failure simulation

Assess relevant failures: unavailable database/network, timeout, dependency failure, expired auth, duplicate/concurrent request, malformed/oversized input, corrupted file, stale data, partial write/restore, old schema/client, and cancellation. Document materially irrelevant exclusions.

## Architectural guardrails

When a rule matters, convert it to automated tests, static checks, lint rules, CI validation, architecture tests, or dependency rules where practical.

Examples:
- no schema mutation during application startup
- no database access from presentation
- no secrets in logs
- no non-HTTPS external fetching
- no unbounded pagination
- no silent exception swallowing

## Regression-to-guardrail

Bug → Root Cause → Fix → Regression Test → Why It Escaped → Guardrail

Prevent the bug class, not only the exact instance, when practical.

## Production incident test

For sensitive changes, an on-call engineer should be able to determine whether failure occurred, where, why, who is affected, whether data is intact, how to stop damage, and how to recover.

## Change budget

Keep changes to the smallest correct architectural scope. Expand only when evidence requires it for correctness, security, integrity, reliability, maintainability, testability, performance, or scalability.

## Definition of done

Before delivery verify, as applicable:
- architecture and existing patterns
- correctness and validation
- authorization and security
- database integrity and transactions
- intentional error handling
- edge cases
- performance
- meaningful/regression tests
- observability
- dependency impact
- CI/build/runtime validation
- documentation
- compatibility
- rollback/recovery

Final reports must state what changed, why, exact verification, CI/runtime results, unverified areas, remaining risks, migration/config impact, compatibility impact, and rollback/recovery considerations.

## Bac Pro invariants

Bac Pro is an Arabic RTL offline-first learning product involving users/accounts, curriculum, progress, exams, mistakes, reviews, local AI models, local files, backup/restore, SQLite/Drift, PostgreSQL/FastAPI, and external network integrations.

Always consider security, data integrity, offline behavior, recovery, and compatibility.

Preferred evolution:
Hardening → Consolidation → Verification → Optimization → Product polish

Never:
Rewrite → Hope → Debug
