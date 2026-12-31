# Security Audit — Bac_pro

**Status:** Partial source review. No active exploitation or production testing performed.

## Confirmed positive controls observed

- Password hashing uses Argon2 via `PasswordHasher`.
- Access JWT decoding specifies HS256, issuer, and audience.
- Refresh tokens are generated with `secrets.token_urlsafe(48)` and stored as SHA-256 hashes.
- Auth endpoints have SlowAPI limits.
- CORS origins are configuration-driven.
- Docker Compose binds the API to loopback and places PostgreSQL on an internal network.
- Dockerfile creates and runs as a non-root user (observed in CI search excerpts; Dockerfile still requires full review).
- Web fetches require HTTPS, disable redirects, set timeouts, and filter to configured trusted domains.

## Findings

### SEC-01 — DNS validation/fetch race in web retrieval
**Severity:** Medium (potential; exploitability not demonstrated)  
**Component:** `server/app/main.py`, `is_safe_web_host` and `web_search`  
**Evidence:** The code resolves a host with `socket.getaddrinfo`, rejects non-global IPs, then later calls `httpx.get(url)`, which performs a separate resolution. DNS answers can change between validation and connection.  
**Impact:** In a hostile DNS/compromised trusted-domain scenario, the fetch could connect to a different destination than the one validated.  
**Remediation:** Bind the actual connection to the validated address while preserving TLS SNI/hostname verification; reject all non-global resolved addresses; revalidate redirects if ever enabled; add deterministic DNS-rebinding tests.  
**Status:** Open; not exploited or retested.

### SEC-02 — Runtime schema mutation
**Severity:** Medium (reliability/integrity risk)  
**Component:** `server/app/main.py` startup  
**Evidence:** Startup calls `create_all`, inspects columns, and runs `ALTER TABLE`; SQL migration files separately define the schema.  
**Impact:** Multiple replicas starting together may race; environments can diverge depending on whether migration scripts or runtime DDL ran.  
**Remediation:** Use one versioned migration mechanism and make application startup read-only with respect to schema.  
**Status:** Open.

### SEC-03 — Forwarded-protocol trust boundary requires deployment verification
**Severity:** Potential risk; not confirmed  
**Component:** `server/app/main.py` security middleware  
**Evidence:** HTTPS enforcement trusts the `x-forwarded-proto` request header.  
**Impact:** If the API is reachable directly from untrusted networks, a caller may supply that header; actual transport security depends on reverse-proxy/network topology.  
**Remediation:** Restrict backend ingress to the trusted proxy and configure trusted proxy handling; test direct and proxied requests.  
**Status:** Not verified; inspect deployment firewall/proxy configuration.

## Not verified

- Complete admin route authorization and IDOR resistance.
- Refresh-token rotation under concurrent requests and reuse detection.
- Password reset/email verification flows.
- Secret leakage across full Git history and all branches.
- Mobile backup encryption and sensitive local data handling.
- Dependency CVEs, license issues, and transitive supply-chain risks.
- Production TLS, database grants, backups, and secret rotation.

## Testing

No penetration test, dependency scanner, secret scanner, or runtime security test was executed in this environment. Do not interpret the above as a security certification.


## Additional URL hardening implemented
- The web-search result parser now rejects malformed ports, all ports other than HTTPS default/443, and URLs containing embedded username/password credentials before host validation or fetching.
- Added regression cases for a trusted hostname using port 8443 and a trusted hostname with embedded credentials.
- This reduces unsafe URL forms and unintended port access; it does **not** close the DNS time-of-check/time-of-use gap described in SEC-01. The actual HTTP connection is still not pinned to the validated DNS address.
- CI for this change is queued; no execution result is claimed yet.
