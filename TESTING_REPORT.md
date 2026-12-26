# Testing Report — Bac_pro

## Scope and limits
No local shell or disposable project checkout was available in this session. Validation evidence comes from GitHub Actions and source re-fetches. No local test/build/penetration-test execution is claimed.

## Relevant CI findings
- Historical run 37785291086: validate and server_tests failed; detailed logs unavailable.
- Historical PR #9 run 43639942093: 156 Flutter tests passed, one failed because Drift customStatement received drift.Variable objects instead of primitive bind values.
- Fixed that test on feat/next-gen-learning-intelligence. The subsequent PR #9 workflow reached a later failure in artifact upload: GitHub Actions artifact storage quota was exhausted. The release APK and AAB had already been built and signed successfully in that run.
- Updated the PR #9 workflow so release artifacts are uploaded only on pushes to main, not pull requests.
- PR #10 earlier failed at Android release build because Gradle reads android/key.properties while the workflow only exported signing values as environment variables.
- Updated PR #10 workflow to create android/key.properties from the signing environment, escape Java properties values, and remove the temporary properties/keystore files on exit.
- Updated both workflows to check formatting rather than silently mutate Dart files. PR artifact retention is one day and artifact upload is gated to main pushes.

## Latest CI at time of report update
- PR #10 branch audit/extreme-review-2026-12, commit 9afad29c0568f0813abdda334b35355263516be2: server_tests passed; validate was queued/in progress. The server run includes the latest URL validation regression tests.
- PR #9 branch feat/next-gen-learning-intelligence, commit db4bb98d012b2a4f33855f215bbc78f676d56844: server_tests passed; validate was still in progress.
- These results are not a full green CI result. Flutter validation has not yet completed for the latest commits.

## Code/test changes on audit branch
- Adaptive planner now counts a linked due mistake and review as one obligation; regression test added.
- Web search URL validation rejects malformed ports, non-443 ports, and embedded URL credentials; regression cases added.
- Workflow now materializes android/key.properties from secrets without printing their values and cleans temporary files.

## Existing tests discovered
Examples: test/adaptive_study_intelligence_test.dart, test/core_services_test.dart, test/core_hardening_test.dart, test/mistakes_reviews_integration_test.dart, test/student_branch_flow_test.dart, test/screen_smoke_test.dart, server/tests/test_web_search.py.

## Outstanding verification
- Wait for Flutter validate jobs on PR #9 and PR #10; inspect failure logs if either fails.
- Run dart format --set-exit-if-changed lib test, flutter analyze, flutter test, and Android release build in a disposable checkout.
- Run pytest -q server/tests with PostgreSQL-backed integration coverage and supported migration upgrade paths.
- Add deterministic DNS-rebinding/connection-pinning tests, refresh-token concurrency/replay tests, Drift migration tests, and local-LLM lifecycle tests.
- Do not merge until required checks are green and remaining security issues have been addressed or explicitly accepted.
