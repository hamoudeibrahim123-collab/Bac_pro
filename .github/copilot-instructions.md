# Bac Pro — Repository Engineering Instructions

@docs/engineering-operating-system.md

## Repository-specific context

Bac Pro is an Arabic RTL, offline-first Flutter/Dart learning product with:
- Drift/SQLite local persistence
- Riverpod state management
- GoRouter navigation
- local/on-device AI and downloadable GGUF models
- PostgreSQL/FastAPI backend
- external network/search integrations
- backup/restore including local curriculum files
- Android production builds and CI/CD

## Non-negotiable repository rules

1. Understand existing implementation before adding an abstraction.
2. Preserve the existing architecture; prefer the smallest correct architectural change.
3. Keep presentation thin; persistence and business workflows belong in their owning layers.
4. Enforce important invariants with database constraints/transactions where practical.
5. Treat all external/user input as untrusted.
6. Never log secrets, tokens, credentials, or sensitive personal data.
7. Never silently swallow important failures.
8. Never manually edit generated Drift files.
9. Alembic is authoritative for server schema; application startup must not mutate production schema.
10. Production-sensitive changes require relevant tests and CI/build/runtime validation.
11. Bug fixes should add regression coverage and consider a guardrail against the bug class returning.
12. Do not claim completion without evidence.

## Baseline validation

Use the smallest relevant validation first, then broaden according to blast radius:
- Dart formatting on changed existing Dart files
- Flutter analyze and affected tests
- backend tests/migrations for server changes
- Docker/runtime smoke for deployment-sensitive changes
- release artifact validation for Android release changes
