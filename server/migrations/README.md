# Bac Pro database migrations

These SQL files define the managed PostgreSQL schema used by the FastAPI identity/session layer.

Apply them in filename order against the production PostgreSQL database.

- 001_identity_sessions_audit.sql adds account suspension/last-seen fields and creates refresh-session and login-audit tables.
- Migrations are idempotent (IF NOT EXISTS) so deployment retries are safe.
- Never expose PostgreSQL directly to the Android application.
- Keep the database connection string and administrative secrets out of Git.
- Local/offline study data remains in Drift/SQLite and does not depend on these migrations.
