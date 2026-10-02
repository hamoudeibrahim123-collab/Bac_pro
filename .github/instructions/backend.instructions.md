---
applyTo: "server/**/*.py,server/**/*.ini,server/**/*.txt,server/**/*.yml,server/**/*.yaml"
---
# Backend Engineering Contract

- Keep FastAPI transport concerns at the boundary and business orchestration in services/domain code.
- Validate and authorize server-side. Use typed request/response contracts and canonical error codes.
- Bound request/response sizes, pagination, concurrency, timeouts, retries, and external dependency usage.
- Multi-step business writes must be transactional, idempotent, or explicitly compensating.
- Never silently swallow important exceptions or leak internals.
- Treat network services as unreliable: handle timeout, unavailable, 429, 5xx, malformed response, and partial failure intentionally.
- Alembic is the authoritative schema evolution path. Application startup must not mutate production schema.
- Health/readiness endpoints must provide operationally meaningful signals.
- Backend changes require focused tests and, for deployment-sensitive changes, migration and Docker/runtime validation.
