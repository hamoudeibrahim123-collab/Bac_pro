# Testing Report — Bac_pro

## Execution limits

No repository commands were executed in this session. The available integration exposed remote GitHub source and Actions metadata, not a local checkout or shell. Changes described below were source-verified, but not run locally.

## Change-specific regression coverage added

- Added a test to test/adaptive_study_intelligence_test.dart for a mistake whose due review points to that same mistake.
- Expected behavior: the planner reports one due learning obligation and chooses the spaced-review action.
- The engine and test source were fetched again from the audit branch after commit and their updated Git blob revisions were confirmed.
- This regression test has not yet been executed to completion by CI.

## CI evidence inspected

Two historical runs must be distinguished:

1. Run 37785291086:
   - validate: failure
   - server_tests: failure
   - e2e and Firebase Test Lab: skipped
   - Job steps/logs were unavailable, so the causes remain unknown.

2. Run 43639942093 for PR #9:
   - validate: failure at the Flutter test step
   - server_tests: success
   - e2e and Firebase Test Lab: skipped
   - Flutter test output: 156 passed, 1 failed.
   - The failing test was student_learning_memory_test.dart: learning context is derived from current durable records.
   - Root cause: Drift customStatement received drift.Variable<int> objects instead of primitive bind values.

A source fix was committed to the existing PR #9 branch feat/next-gen-learning-intelligence: customStatement now receives primitive integers/strings. The updated file was fetched again and confirmed to contain no drift.Variable.withInt/withString calls.

## CI after the repair

- PR #9 commit db875227c321c0d0bf2158bcc0ea4e1cb676fbd0: GitHub Actions run 51195655533. server_tests completed successfully. validate was still in progress at the latest check; it had reached Drift code generation.
- PR #10 commit c9a81f45673f480214bad44afe27625cfdd3cfd6: GitHub Actions run 51195754606. server_tests completed successfully. validate was still in progress at the latest check, during Flutter setup.
- These are real CI results, but neither Flutter validation job had completed at the latest observation.

## Existing tests discovered

Examples include:
- test/adaptive_study_intelligence_test.dart
- test/core_services_test.dart
- test/core_hardening_test.dart
- test/mistakes_reviews_integration_test.dart
- test/student_branch_flow_test.dart
- test/screen_smoke_test.dart
- server/tests/test_web_search.py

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

- Adaptive planner duplicate due-review counting (regression test added; CI validation pending).
- DNS rebinding/SSRF transport behavior.
- Concurrent refresh-token rotation.
- Drift migration upgrade and interrupted migration behavior.
- LLM download range handling, cancellation, model switch, and concurrent calls.
- Full offline/restart/sync user journeys.

No test pass rate or coverage percentage is reported for the current patches until the outstanding Flutter CI jobs complete.
