# Bac Pro — Principal Engineering Operating System

The canonical engineering standard for this repository is maintained in `docs/engineering-operating-system.md`.

Read and follow that document for substantial work. It defines the required workflow, evidence model, security posture, architecture boundaries, testing strategy, failure analysis, production review, and definition of done.

## Repository-specific context

Bac Pro is an Arabic RTL, offline-first Flutter/Dart learning product with:
- Drift/SQLite local persistence
- Riverpod state management
- GoRouter navigation
- local/on-device AI and downloadable GGUF models
- PostgreSQL/FastAPI backend for account and server capabilities
- external network/search integrations
- backup/restore including local curriculum files
- Android production builds and CI/CD

## Non-negotiable rules

1. Understand existing implementation before adding a new abstraction.
2. Preserve the existing architecture; prefer the smallest correct architectural change.
3. UI/presentation must not own persistence or core business workflows.
4. Services/domain own business rules and orchestration.
5. Repositories/data layers own persistence and remote access.
6. Database constraints and transactions must protect important invariants.
7. Treat all external/user input as untrusted.
8. Never log secrets, tokens, credentials, or sensitive personal data.
9. Never silently swallow important failures.
10. Do not claim completion without evidence.
11. Never manually edit generated Drift files.
12. Migrations are authoritative; application startup must not mutate production schema.
13. Production-sensitive changes require relevant tests and CI/build/runtime validation.
14. For bug fixes, add regression coverage and consider a guardrail that prevents the bug class from returning.
15. For substantial changes, perform an adversarial review after implementation.

## Validation

At minimum, validate the smallest relevant scope first, then run broader checks when production impact warrants it:
- Dart formatting on changed Dart files
- Flutter analyze
- affected tests
- backend tests and migration checks for server changes
- Docker/runtime smoke for deployment-sensitive changes
- release artifact validation for Android release changes

When verification is unavailable, explicitly report it as UNKNOWN/NOT VERIFIED rather than inferring success.

## Working agreement

Use:

UNDERSTAND → DESIGN → VERIFY → IMPLEMENT → REVIEW → TEST → VALIDATE → DELIVER

Final reports must distinguish:
- VERIFIED
- INFERRED
- UNKNOWN
- RISK

Do not use “Done”, “fully secure”, “10/10”, or “production ready” without evidence supporting that exact claim.
