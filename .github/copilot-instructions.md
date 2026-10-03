# Bac Pro — Engineering Instruction Entry Point

Read these in order:
1. `docs/engineering/operating-system.md` — global engineering law.
2. The applicable `.github/instructions/*.instructions.md` files — domain contracts.
3. `docs/engineering/workflows.md` — execution protocol.
4. `docs/engineering/evidence.md` and `docs/engineering/production-gates.md` when verification/release status matters.

## Repository context

Bac Pro is an Arabic RTL, offline-first Flutter/Dart learning product using Drift/SQLite, Riverpod, GoRouter, local GGUF AI models, PostgreSQL/FastAPI, external network/search integrations, backup/restore with curriculum files, Android releases, and CI/CD.

## Non-negotiable behavior

- Inspect the repository and affected callers/contracts before non-trivial changes.
- Preserve architecture and use the smallest correct change.
- Treat all input as untrusted and enforce security server-side.
- Protect database invariants with constraints/transactions where practical.
- Never manually edit generated Drift files.
- Alembic is authoritative for server schema; runtime startup must not mutate production schema.
- Never silently swallow important failures or log secrets/sensitive data.
- Production-sensitive changes require relevant tests and validation.
- Convert important bugs into regression tests and guardrails.
- Distinguish VERIFIED / INFERRED / UNKNOWN / RISK.
- Never claim completion without evidence.

## Baseline validation

Start narrow, then broaden by blast radius:
- changed Dart formatting + Flutter analyze/tests
- backend tests + migrations for server changes
- Docker/runtime smoke for deployment changes
- release artifact validation for release changes
