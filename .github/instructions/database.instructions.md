---
applyTo: "lib/database/**/*.dart,server/alembic/**/*.py,server/app/**/*.py"
---

# Database-specific rules

- Treat schema as a long-term contract.
- Review PK/FK/UNIQUE/CHECK/NOT NULL constraints, indexes, cascades, transactions, query plans, pagination, and concurrency.
- Put important invariants in database constraints when practical.
- Never rely only on application checks for database-enforceable integrity.
- Migrations are the single source of truth for production schema evolution.
- Never combine authoritative migrations with startup create_all/schema mutation or ad-hoc production ALTER statements.
- Test migrations against representative existing schemas/data.
- For large datasets, verify bounded queries and index/FTS usage instead of in-memory scans.
- Backup/restore changes must account for relational state and referenced files.
