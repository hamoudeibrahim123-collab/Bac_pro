# Bac Pro Production Gates

These gates prevent "looks ready" from becoming "released".

## Security Gate

PASS only when relevant authentication, authorization, input validation, secret handling, external-network, file, replay/concurrency, and resource-boundary checks are verified.

## Data Gate

PASS only when schema integrity, migrations, constraints, transactions, persistence compatibility, and relevant backup/restore behavior are verified.

## Reliability Gate

PASS only when relevant dependency failures, timeouts, retries, cancellation, partial failure, recovery, and observability behavior are verified.

## Test Gate

PASS only when relevant unit/integration/regression/security/failure/concurrency/E2E tests pass for the change's blast radius.

## CI Gate

PASS only for the exact candidate commit with required workflows/checks successful.

## Runtime Gate

PASS only when relevant Docker/API/database/application runtime smoke checks succeed.

## Release Gate

PASS only when the actual release artifact is built, signed as required, installable/launchable, and a critical user path is validated.

## Backup Gate

PASS only after a real restore path has been exercised and relational state plus referenced files/integrity have been verified.

## Observability Gate

PASS only when an operational failure can be detected, correlated, diagnosed, and recovered without exposing secrets or sensitive data.

## Decision rule

A gate is one of:

- PASS
- PARTIAL
- FAIL
- UNKNOWN

UNKNOWN is not PASS.

P0/P1 findings block unrelated release work until resolved or explicitly accepted by an authorized human decision.
