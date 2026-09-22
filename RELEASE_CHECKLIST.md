# Bac Pro release checklist

## Completed in repository

- Offline-first curriculum storage and retrieval.
- PDF source metadata, SHA-256 deduplication, page/source context.
- Local GGUF AI boundary with grounded curriculum Q&A.
- Free trusted web fallback.
- SearXNG primary + DDGS fallback.
- Full HTML extraction with Trafilatura.
- Trusted-domain ranking and filtering.
- SSRF-oriented DNS/public-address checks.
- Web retrieval security tests.
- PostgreSQL-backed server CI.
- Release build refuses debug signing fallback.
- Android CI verifies APK signing.

## Zero-cost deployment target

Bac Pro is designed to remain fully usable without a hosted backend, paid API, paid AI service, VPS, or custom domain. The core path is local and offline-first:

`Flutter app -> Drift/SQLite -> imported curriculum -> local GGUF AI`

Web retrieval is an optional enhancement. It must never be required for the core study, curriculum, exam, statistics, backup, or local-AI features.

## Optional environment-dependent gates

These are only needed if online services, cloud sync, Google sign-in, or a public release pipeline are enabled:

1. Public domain/DNS and HTTPS.
2. Hosted VPS and PostgreSQL.
3. Google OAuth configuration.
4. Android release keystore and its passwords.
5. GitHub Actions release secrets/variables.
6. Real device acceptance test with the signed APK.
7. Backup/restore drill for any deployed server database.

None of these should block the zero-cost offline application.
