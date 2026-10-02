---
applyTo: ".github/workflows/**/*.yml,.github/workflows/**/*.yaml,Dockerfile,docker-compose*.yml,**/Dockerfile,android/**,web/**"
---
# Delivery Engineering Contract

Production validation must distinguish:
- source/tests passing
- CI passing
- runtime smoke passing
- release artifact validated
- production deployment validated

For deployment-sensitive changes verify as applicable:
- formatting/analyze/tests
- dependency/security audit
- migrations
- Docker build/runtime
- API health/readiness
- Flutter web build
- Android APK/AAB signing and install compatibility
- configuration/secrets
- rollback/recovery
- observability

Never claim release readiness from compilation alone.
