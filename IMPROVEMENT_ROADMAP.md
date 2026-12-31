# Improvement Roadmap — Bac_pro

## Critical
- Retrieve and diagnose the failed GitHub Actions run; restore a green baseline.
- Verify production deployment ingress, proxy trust, secrets, and database backup/restore.
- Run secret and dependency vulnerability scans across all branches and history.

## High
- Fix due-review double counting in adaptive study planning and add regression tests.
- Consolidate backend schema management under a single migration authority.
- Harden DNS validation so the checked address is the address actually connected to.
- Add tests for refresh-token concurrency/reuse and admin authorization.
- Test local LLM download cancellation, malformed range responses, and model-switch recovery.

## Medium
- Make CI format checking non-mutating and establish a fatal analyzer warning policy.
- Centralize mastery, accuracy, and due-review calculations.
- Add end-to-end offline/restart and exam-completion journeys.
- Add an Arabic curriculum-grounded AI evaluation set and prompt-injection tests.
- Review backup/export/import privacy and schema compatibility.

## Low
- Profile adaptive planner complexity and dashboard rebuild/query behavior.
- Add structured diagnostics for swallowed exceptions and AI failures.
- Review unused dependencies and generated-code lint exclusions.

## Strategic
- Calibrate mastery/readiness against observed student outcomes.
- Introduce prerequisite/concept graph only with a maintained curriculum ontology.
- Consider a validated spaced-repetition algorithm only after defining data and evaluation requirements.

Estimates are intentionally omitted until full source coverage and implementation constraints are known.
