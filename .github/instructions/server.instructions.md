---
applyTo: "server/**/*.py,server/**/*.ini,server/**/*.txt,server/**/*.yml,server/**/*.yaml"
---

# Backend-specific rules

- Keep FastAPI transport concerns at the API boundary and business orchestration in domain/service code.
- Validate and authorize server-side.
- Use typed request/response models and the canonical error contract.
- Never leak stack traces, secrets, credentials, internal paths, or sensitive data.
- Treat external URLs and uploaded content as hostile input.
- Bound request size, response size, timeouts, pagination, concurrency, and external dependency usage.
- Use transactions for multi-step business operations and idempotency where retry-sensitive.
- Health/readiness must reflect meaningful dependency state.
- Alembic is authoritative; application startup must not mutate production schema.
- Production changes require relevant tests, migration verification, and Docker/runtime smoke.
- Dependency changes require compatibility and vulnerability review.
