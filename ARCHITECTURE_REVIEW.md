# Architecture Review — Bac_pro

## Observed architecture

- Flutter application using Riverpod, GoRouter, Drift/SQLite.
- Local-first study data and a local LLM integration.
- FastAPI service for identity and web retrieval, backed by PostgreSQL.
- Separate server SQL migration scripts and Drift's own schema migration strategy.
- Repository/service/provider layers, with some learning calculations also present in UI consumers.

## Findings

1. **Schema ownership split:** server ORM startup DDL and SQL migration files overlap. Consolidate server schema evolution.
2. **Study-intelligence duplication:** adaptive planning, mastery, statistics, and report services calculate related values in different places. Establish canonical domain functions for mastery, due reviews, and accuracy.
3. **Presentation/domain boundary:** dashboard and study screens derive complex learning metrics while rendering. Move calculations to tested domain/query services.
4. **AI integration boundary:** local model, web retrieval, prompt construction, and output validation should be behind typed interfaces with explicit failure states.
5. **Offline/sync contract:** README describes offline-first behavior and server capabilities, but no end-to-end sync protocol was established in this partial inspection. Treat synchronization semantics as unverified rather than implemented.
6. **Observability:** silent catches and swallowed cleanup errors in auth/model lifecycle code need classification and structured diagnostics.

## Recommendations

- Keep Drift as the local source of truth; introduce explicit synchronization contracts only when conflict resolution, identity mapping, and data ownership are specified.
- Centralize educational metrics in pure domain functions with versioned formulas.
- Separate AI provider orchestration from prompt templates and response validation.
- Make startup migrations deterministic and externally managed.
- Add architecture tests for dependency direction and critical data-flow boundaries.

## Limitations

This is a source-based partial review, not a complete dependency graph. No full-tree scan or runtime tracing was possible.
