# Final Project Status — Bac_pro

**Status:** Hardening in progress. Not production-certified.

## Changes implemented
- Created isolated audit branch audit/extreme-review-2026-12 and ten audit/report files.
- Fixed duplicate due-mistake/review counting in the adaptive study planner and added a regression test.
- Fixed a failing Drift test on the existing PR #9 feature branch.
- Hardened web-search result URL validation against malformed ports, non-443 ports, and embedded credentials, with regression cases.
- Fixed Android CI signing setup by creating android/key.properties from CI secrets and cleaning up temporary signing files.
- Changed Dart format CI to a non-mutating check.
- Gated release artifact uploads to main pushes to avoid pull-request failures from exhausted Actions artifact storage.

## Latest CI evidence
- PR #10 latest observed commit 9afad29c0568f0813abdda334b35355263516be2: server_tests passed; Flutter validate was in progress.
- PR #9 latest observed commit db4bb98d012b2a4f33855f215bbc78f676d56844: server_tests passed; Flutter validate was in progress.
- Earlier PR #10 release build failed because android/key.properties was missing; a workflow correction has been committed and is being tested.
- Earlier PR #9 run built release artifacts but failed uploading them because the Actions artifact storage quota was exhausted; the workflow now skips artifact upload on PRs.
- No full green CI result is claimed until both Flutter jobs complete.

## Open risks
- DNS rebinding/TOCTOU SSRF: host DNS is checked, but HTTP connection resolution is not pinned to the checked address.
- Runtime schema mutation competes with SQL migration files.
- HTTPS forwarded-header trust depends on deployment proxy/network restrictions.
- Refresh-token concurrency/replay behavior needs PostgreSQL tests.
- LLM model download/switch lifecycle needs fault-injection tests.
- Dependency vulnerability, full secret-history, production infrastructure, educational efficacy, and runtime performance audits remain incomplete.

## Safety and merge status
- PR #10: https://github.com/hamoudeibrahim123-collab/Bac_pro/pull/10
- PR #9: https://github.com/hamoudeibrahim123-collab/Bac_pro/pull/9
- main has not been modified or merged.
- No production data, deployment, or secret values were accessed or changed.
- Do not merge until Flutter CI is green and the high-priority security issues have an explicit remediation/acceptance decision.
