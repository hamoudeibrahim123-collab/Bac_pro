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

## Final environment-dependent gates

These cannot be fabricated in source control:

1. Production domain/DNS.
2. Production VPS and HTTPS certificate.
3. Production PostgreSQL password and application secrets.
4. Google OAuth client configuration.
5. Android release keystore and its passwords.
6. GitHub Actions release secrets/variables.
7. Real device acceptance test with the signed APK.
8. A real backup/restore drill.

The source tree is prepared for these gates; they are deployment credentials and infrastructure rather than missing application code.
