---
applyTo: "**"
---
# Reliability Engineering Contract

Assume databases, networks, filesystems, AI models, migrations, and external APIs can fail.

For relevant changes define:
- timeout behavior
- retryability and backoff
- idempotency
- cancellation
- partial-write behavior
- recovery path
- observability

Failures must be safe, recoverable where possible, and observable.

Backup/restore is a production workflow: validate both relational state and referenced files, integrity, version compatibility, and actual restore behavior.

Concurrency must be considered for retries, double taps, duplicate requests, stale state, token replay, and concurrent updates.
