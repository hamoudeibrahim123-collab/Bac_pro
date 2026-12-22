# Testing Report — Bac_pro

## Executed in this audit

No repository commands were executed. The available integration exposed remote GitHub source and Actions metadata, not a local checkout or shell.

## CI evidence inspected

For commit `43a7e8e842e3699a95a84ab8d4988187749d65fc`, GitHub Actions returned a Flutter CI run with:
- `validate`: failure
- `server_tests`: failure
- `e2e`: skipped
- `Firebase Test Lab Robo`: skipped

Attempted job-log retrieval returned missing/deleted log blobs. Failure causes remain unknown.

## Existing tests discovered

Examples include:
- `test/adaptive_study_intelligence_test.dart`
- `test/core_services_test.dart`
- `test/core_hardening_test.dart`
- `test/mistakes_reviews_integration_test.dart`
- `test/student_branch_flow_test.dart`
- `test/screen_smoke_test.dart`
- `server/tests/test_web_search.py`

This list is illustrative, not a complete inventory.

## Required verification

Run in a disposable checkout:
```bash
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
python -m compileall -q server/app
pytest -q server/tests
```

Also run PostgreSQL-backed integration tests and migration tests from each supported prior schema version. Do not run production migrations as part of test setup.

## Coverage gaps suggested by inspected code

- Adaptive planner duplicate due-review counting.
- DNS rebinding/SSRF transport behavior.
- Concurrent refresh-token rotation.
- Drift migration upgrade/downgrade and interrupted migration behavior.
- LLM download range handling, cancellation, model switch, and concurrent calls.
- Full offline/restart/sync user journeys.

No test pass rate or coverage percentage is reported because no test command was executed.
