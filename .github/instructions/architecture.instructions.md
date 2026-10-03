---
applyTo: "**"
---
# Architecture Engineering Contract

Read `docs/engineering/operating-system.md` first.

- Preserve the established feature-first architecture unless evidence proves it cannot satisfy a requirement.
- UI/presentation owns rendering and interaction; state owns UI lifecycle; services own business orchestration; repositories own persistence/remote access; database owns enforceable integrity; API owns transport/auth/validation.
- Before adding an abstraction, search for an existing owner and callers. Do not create parallel services, repositories, retrieval layers, or intelligence abstractions.
- For non-trivial changes perform blast-radius analysis: callers, contracts, persisted data, migrations, clients, tests, deployment, rollback.
- Prefer the smallest correct change. Expand scope only when required by correctness, security, integrity, reliability, maintainability, testability, performance, or scalability.
- Contract changes must be traced DB → migration → backend → API → client → repository → state → UI → tests → docs.
- Every meaningful bug fix should produce regression coverage and, where practical, an automated guardrail against the bug class.
