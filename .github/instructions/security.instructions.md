---
applyTo: "**"
---
# Security Engineering Contract

Treat every external, user, persisted, and inter-service input as untrusted.

Review:
- authentication, authorization, session lifecycle, token rotation/replay
- injection and unsafe parsing
- SSRF, redirects, DNS rebinding, private/metadata IP access
- file type/size/path/extraction safety
- resource exhaustion and unbounded operations
- secret and sensitive-data exposure
- dependency and supply-chain risk
- duplicate/replay/concurrent mutations
- backup/restore confidentiality and integrity

Rules:
- Server-side authorization is mandatory; client validation is never a security boundary.
- Use HTTPS for external network access where applicable and bound size, time, redirects, concurrency, and retries.
- Never log passwords, tokens, credentials, API keys, or sensitive personal data.
- Do not invent vulnerabilities. Record severity, evidence, exploit path, root cause, and remediation.
- Security-sensitive changes require adversarial review plus targeted regression/security tests.
