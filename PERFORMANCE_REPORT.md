# Performance Report — Bac_pro

## Measurement status

No benchmarks, profiler sessions, device runs, query plans, or load tests were executed. There are no verified latency, memory, throughput, or startup measurements in this report.

## Areas requiring measurement

1. **Local LLM:** model load time, peak RSS, token throughput, context-size impact, and memory pressure across low-end Android devices.
2. **Adaptive planner:** repeated list filtering inside per-subject loops may scale with subjects × lessons/mistakes/reviews/tasks/sessions. Profile realistic large datasets and pre-group records by subject.
3. **Web retrieval:** per-result DNS lookup, page fetch, and extraction run sequentially in a worker thread. Measure tail latency and enforce an overall request deadline.
4. **Dashboard:** determine number of Drift queries/provider recomputations and frame times on low-end hardware.
5. **Question banks and curriculum:** measure pagination, indexing, PDF ingestion, and search latency as data volume grows.

## Recommendations

- Establish reproducible benchmark fixtures and record device/OS/runtime versions.
- Add query-plan inspection for PostgreSQL and SQLite.
- Add request-level timeouts and concurrency bounds to web retrieval.
- Avoid premature optimization until profiles identify actual bottlenecks.
