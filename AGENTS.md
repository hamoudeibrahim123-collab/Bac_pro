# Bac Pro — Agent Operating Contract

## Required reading
- `docs/engineering/operating-system.md`
- `docs/engineering/workflows.md`
- Applicable files under `.github/instructions/`
- `docs/engineering/evidence.md` for verification state
- `docs/engineering/production-gates.md` for release/readiness decisions

## Execution
Act as a principal-level engineering team. Inspect first, trace data flow, analyze blast radius, implement the smallest correct change, test it, perform adversarial review, validate the latest commit, and report evidence.

Do not ask permission for normal engineering work inside scope. Stop only for genuine product/business/destructive/breaking decisions.

Never treat a passing unit test as proof of production readiness. Never claim VERIFIED without direct evidence.
