# Bac Pro Evidence Ledger

Use this document as the durable record of engineering confidence. Do not mark a claim VERIFIED without direct evidence.

## Status vocabulary

- VERIFIED — demonstrated by source inspection, automated test, CI, runtime, database, artifact, or authoritative external evidence.
- INFERRED — logically supported but not directly demonstrated.
- UNKNOWN — not verified.
- RISK — plausible failure or exposure requiring investigation/mitigation.

## Evidence record

For every production-sensitive batch record:

| Area | Status | Evidence | Scope / Date | Remaining risk |
|---|---|---|---|---|
| Architecture | | | | |
| Security | | | | |
| Database | | | | |
| API | | | | |
| Flutter | | | | |
| Reliability | | | | |
| Backup/Restore | | | | |
| CI/CD | | | | |
| Release | | | | |
| Observability | | | | |

## Rules

- CI results apply to the exact commit they ran against.
- A stale CI run does not verify a newer commit.
- A unit test does not verify runtime integration.
- A successful backup does not verify restore.
- A successful build does not verify installability.
- UNKNOWN must remain UNKNOWN until evidence exists.
- Record failed validation and the root cause; do not erase history by rerunning without diagnosis.
