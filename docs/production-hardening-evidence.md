# Production Hardening Evidence Ledger

## Scope

Branch: `production-hardening`
Base: `main`
PR: #7
Latest implementation SHA: `61262eb7c0ed3d29266f5fe6034615f36e7aa14d`

## VERIFIED by repository evidence

- Alembic is the authoritative server schema mechanism; application startup does not call SQLAlchemy `create_all`.
- Server container applies `alembic upgrade head` before Uvicorn.
- PostgreSQL is isolated from host publication; API has a separate egress network.
- Authentication session creation is transaction-owned by the caller.
- Refresh tokens are rotated and revoked atomically.
- Curriculum chunk replacement and FTS synchronization occur in one Drift transaction.
- Curriculum retrieval uses SQLite FTS5 candidates before domain ranking.
- Exam answer + learning outcome writes are transactional.
- Backup v2 includes curriculum file bytes, hashes, and supported local preferences, with staged file validation and rollback cleanup.
- Local GGUF model imports/downloads enforce size, magic-byte, and SHA-256 checks.
- API responses carry request IDs, including handled HTTP/validation errors.
- External web search rejects non-HTTPS URLs and unvalidated redirects; failed source fetches are observable and skipped.
- Google identity validation checks issuer, subject, email, and email verification.
- Flutter authentication now distinguishes invalid-session responses from transient restore failures so offline/network failures do not silently erase a usable refresh credential.
- CI contains an architecture guardrail against application-side schema mutation.

## CI verification state

The latest validation run is intentionally treated as **PENDING** until the current commit finishes all gates. The previous server run failed only because the web-search test double lacked the newly required HTTP status field; that regression was corrected before this run.

Required gates:
- Server migrations
- Migration downgrade/upgrade smoke
- Server tests
- Dependency audit
- Docker compose validation
- Docker runtime health
- Flutter formatting
- Flutter analyze
- Flutter tests
- Flutter web release build

## NOT YET VERIFIED

- Real signed Android APK/AAB installation on physical devices.
- Android 16 KB page-alignment installation compatibility on target hardware.
- Real Google OAuth flow with production credentials.
- Full backup/restore round-trip on a real device, including filesystem + preferences.
- Large-corpus retrieval benchmark and query-plan measurements.
- Real notification scheduling across Android lifecycle/reboot/permission states.
- Real Arabic OCR accuracy on representative educational material.
- Production PostgreSQL backup restore drill with real deployed data.
- Multi-instance rate-limit behavior and distributed observability.
- End-to-end production HTTPS/DNS/reverse-proxy deployment.

## Remaining risk classes

### P1
- Runtime/release validation gates above remain unverified.
- Flutter/CI must be green on the latest commit before the hardening branch is considered closed.

### P2
- Web retrieval still has a defense-in-depth DNS rebinding/TOCTOU limitation because hostname validation and socket connection are not cryptographically pinned to one resolved address.
- Observability is improved with request IDs and structured key/value logs, but centralized metrics/tracing/error tracking are not implemented.
- The API currently uses the database owner role; PostgreSQL RLS is therefore not the primary authorization boundary. API authorization remains the enforced application boundary.

### P3
- UI/business-logic consolidation and systematic accessibility review remain product-quality work rather than blockers for the current hardening gate.

## Evidence rule

No item in this document is marked VERIFIED solely because code exists. Runtime claims require CI, integration, device, or deployment evidence.
