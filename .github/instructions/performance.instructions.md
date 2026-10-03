---
applyTo: "lib/**/*.dart,server/**/*.py"
---
# Performance Engineering Contract

Do not optimize by intuition alone.

Look for:
- N+1 queries
- full scans
- unbounded queries/payloads
- in-memory filtering of large datasets
- repeated parsing/computation
- expensive Flutter rebuilds
- synchronous UI blocking
- unbounded memory/disk/network work

Think at 100, 10,000, and 100x current data.

Prefer indexed/push-down queries, bounded pagination, incremental work, and measured improvements. Preserve correctness and failure behavior while optimizing.
