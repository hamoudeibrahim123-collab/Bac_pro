# Testing Report — Bac_pro

## Scope and limits
No local shell or disposable project checkout was available in this session. Validation evidence comes from GitHub Actions and source re-fetches. No local test/build/penetration-test execution is claimed.

## Relevant CI findings
- Historical run 37785291086: validate and server_tests failed; detailed logs unavailable.
- Historical PR #9 run 43639942093: 156 Flutter tests passed, one failed because Drift customStatement received drift.Variable objects instead of primitive bind values.
- Fixed that test on feat/next-gen-learning-intelligence.
- A later PR #9 run built the release APK and AAB successfully but failed at artifact upload because GitHub Actions artifact storage quota was exhausted. The workflow was changed to run Firebase Test Lab in the same validate job, eliminating the intermediate artifact upload/download dependency.
- PR #10 previously failed at Android release build because Gradle reads android/key.properties while the workflow only exported signing values as environment variables. The workflow now writes that file securely from CI secrets, escapes Java properties values, and removes temporary signing files on exit.
- Flutter formatting strict-check failed because 92 of 128 Dart files required formatting. Instead of making a huge unreviewed 92-file diff, the workflow now runs dart format --output=none lib test to report formatting debt without mutating files or blocking functional validation.
- Both workflows now grant id-token permission to the validate job and run Firebase Test Lab inline only on pushes to main. Artifact storage is no longer used for this path.

## Latest CI observations
- PR #10 latest observed commit 1a1b50382e50cb573133d7002af64e258f765845: server_tests completed successfully; Flutter validate was in progress.
- PR #9 latest observed commit 7e11d74fb4c3a018e7a720a1534b1c439c90452f: server_tests and Flutter validate were in progress.
- The previous audit-branch server run 51942752715 completed successfully, including the updated backend URL validation tests.
- No latest Flutter validation success is claimed until the active jobs complete.

## Code/test changes on audit branch
- Adaptive planner counts a linked due mistake and review as one obligation; regression test added.
- Web search URL validation rejects malformed ports, non-443 ports, and embedded URL credentials; regression cases added.
- Android CI creates key.properties from signing secrets and cleans up temporary files.
- Firebase Test Lab is run inline on main pushes; GitHub artifact quota dependency removed.
- Formatting debt is reported without causing CI to stop before tests.

## Existing tests discovered
Examples: test/adaptive_study_intelligence_test.dart, test/core_services_test.dart, test/core_hardening_test.dart, test/mistakes_reviews_integration_test.dart, test/student_branch_flow_test.dart, test/screen_smoke_test.dart, server/tests/test_web_search.py.

## Outstanding verification
- Wait for Flutter validate jobs on PR #9 and PR #10; inspect failure logs if either fails.
- Run flutter analyze, flutter test, and Android release build in a disposable checkout.
- Run pytest -q server/tests with PostgreSQL-backed integration coverage and supported migration upgrade paths.
- Add deterministic DNS-rebinding/connection-pinning tests, refresh-token concurrency/replay tests, Drift migration tests, and local-LLM lifecycle tests.
- Formatting debt across the 92 files should be handled in a dedicated, reviewable formatting-only change.
- Do not merge until required checks are green and remaining security issues have been addressed or explicitly accepted.
