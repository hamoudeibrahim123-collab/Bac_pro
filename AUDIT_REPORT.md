# Bac_pro — Codebase Audit Report

**Audit branch:** `audit/extreme-review-2026-12`  
**Target baseline:** repository default branch `main`  
**Scope status:** Partial remote-source audit; not a complete repository audit.  
**Execution status:** No local checkout or shell/runtime was available. No test, analyzer, build, penetration test, or benchmark is claimed as executed.

## Executive summary

The repository is a Flutter/Dart offline-first learning application with a FastAPI/PostgreSQL identity and web-search service. Initial source inspection confirms meaningful test and CI infrastructure, but several areas require remediation or deeper verification.

## Confirmed findings

1. **Study-plan review work can be double-counted.** In `lib/core/services/study_intelligence/adaptive_study_engine.dart`, `candidate.dueReviews` is assigned `dueMistakes + dueReviews`. The first count includes due open mistakes; the second counts scheduled review rows linked to those mistakes. A single learning item represented in both collections can inflate priority and allocated review time. Add a regression test and define one canonical due-review count.
2. **CI does not enforce formatting cleanliness.** `.github/workflows/flutter.yml` runs `dart format lib test`, which rewrites files in the runner rather than checking the committed tree. Replace with `dart format --set-exit-if-changed lib test` after confirming generated-source policy.
3. **CI analyzer permits warnings and infos.** The same workflow invokes `flutter analyze --no-fatal-infos --no-fatal-warnings`. This can allow quality regressions to pass. Establish an explicit warning policy and progressively make relevant diagnostics fatal.
4. **Backend schema ownership is ambiguous.** `server/app/main.py` calls `Base.metadata.create_all` and performs runtime column additions, while `server/migrations/*.sql` and deployment docs describe ordered migrations. Consolidate schema changes under one migration authority; avoid concurrent startup DDL.
5. **Study confidence is a derived score, not calibrated confidence.** `AdaptiveMasteryEngine.update` derives confidence from the resulting mastery number. Do not present this as a validated probability of recall without calibration data.
6. **Web retrieval has a DNS time-of-check/time-of-use risk.** `is_safe_web_host` resolves and checks addresses, then `httpx.get(url)` resolves the hostname again. This is a potential SSRF hardening gap, not a demonstrated exploit. Pin/validate the actual connection destination or use a transport that enforces the validated address and TLS hostname.
7. **AI model lifecycle needs stronger failure-path coverage.** `local_llm_service.dart` handles partial downloads and SHA-256 checks, but current source inspection does not establish safe behavior for malformed range responses, cancellation, concurrent generation, storage exhaustion, or model-switch failures.

## CI evidence

The accessible GitHub Actions run associated with commit `43a7e8e842e3699a95a84ab8d4988187749d65fc` reports Flutter CI conclusion `failure`. Jobs `validate` and `server_tests` failed; `e2e` and Firebase Test Lab were skipped. GitHub returned unavailable/deleted job-log blobs, so the causes are **not verified**.

## Scope and limitations

Inspected source/configuration includes `README.md`, `pubspec.yaml`, `analysis_options.yaml`, Flutter/server workflow YAML, `server/app/main.py`, selected server tests and migrations, Docker Compose, server requirements, Drift database definitions, adaptive study/mastery logic, auth client/repository, student learning memory, local LLM lifecycle, and existing `ARCHITECTURE_AUDIT.md`.

Not yet systematically inspected: every Dart/Python file, all database migrations and generated code, all navigation/UI flows, full AI prompt/retrieval stack, all backend endpoints, complete test inventory, dependency advisories, release/deployment settings, and all branches. No complete coverage claim is made.

## Baseline facts

- Default branch: `main`; project version: `1.3.1+5`.
- Repository is private.
- Flutter CI pins Flutter `3.47.4`; server CI uses Python `3.13`.
- GitHub connector does not expose a local working tree, uncommitted changes, or local toolchain state.
- The repository has additional branches including `production-hardening`, `improve/stability-quality`, and `feat/next-gen-learning-intelligence`.

## Next audit steps

1. Retrieve and diagnose failed CI logs when available.
2. Inspect complete source tree and all critical flows.
3. Add tests for due-review de-duplication and study-plan invariants.
4. Review auth refresh rotation, admin authorization, host/HTTPS trust boundaries, and web-fetch SSRF controls.
5. Validate Drift migration paths from every supported schema version.
6. Run Flutter/Dart/Python tests and builds in a real checkout.
7. Run dependency and secret scanning, then document exact tool output.
