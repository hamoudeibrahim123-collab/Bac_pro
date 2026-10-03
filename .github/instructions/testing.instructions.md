---
applyTo: "test/**/*.dart,server/tests/**/*.py,.github/workflows/**/*.yml,.github/workflows/**/*.yaml"
---
# Verification Engineering Contract

Test behavior and failure modes, not implementation trivia.

Use the smallest relevant layer:
- unit for deterministic business rules
- integration for repositories/database/API contracts
- regression for discovered bugs
- security for abuse/security boundaries
- failure for outages, timeouts, corruption, cancellation
- concurrency for duplicate/racing mutations
- E2E for critical user journeys
- release smoke for real artifacts/runtime

When a test fails:
1. reproduce;
2. diagnose root cause;
3. classify code vs environment vs flaky failure;
4. fix the cause;
5. preserve/add regression coverage;
6. rerun the relevant validation.

Never weaken or rewrite a test solely to obtain green CI.
Coverage is evidence, not proof of correctness.
