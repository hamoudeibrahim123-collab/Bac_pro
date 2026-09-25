# Bac Pro private API

The account service is optional. The Android app remains fully usable offline without an account.

## Security

- FastAPI + PostgreSQL on a private Docker network.
- Argon2id password hashing.
- 15-minute access JWTs by default.
- 30-day rotating refresh tokens stored only as SHA-256 hashes.
- Login/register/refresh/logout audit events.
- Client IPs are HMAC-hashed in audit logs, not stored in plaintext.
- Configurable audit retention.
- Authentication endpoints are rate limited.
- Strict CORS allow-list.
- HTTPS is enforced at the API boundary using X-Forwarded-Proto.
- The API container is non-root and PostgreSQL is not published to the host.
- Secrets live in .env and must never be committed.
- Put a TLS reverse proxy (Caddy, Nginx, Traefik, or a managed HTTPS load balancer) in front of 127.0.0.1:8000.

## Deploy

1. Copy server/.env.example to server/.env.
2. Replace every CHANGE_ME value and set your real domain in ALLOWED_HOSTS and CORS_ORIGINS.
3. Run docker compose -f server/docker-compose.yml up -d --build from the repository root.
4. Configure the reverse proxy to forward HTTPS traffic to 127.0.0.1:8000 and preserve X-Forwarded-Proto.
5. Configure the Android app with the same HTTPS API URL, or build with --dart-define=BAC_PRO_API_URL=https://api.example.com.

Cloud AI fallback:
- `AI_API_BASE_URL`: base URL of an OpenAI-compatible provider, for example `https://api.example.com/v1`.
- `AI_API_KEY`: provider secret, stored only in the server environment and never in the Flutter app.
- `AI_MODEL`: model identifier accepted by the provider.
- `AI_TIMEOUT_SECONDS`: provider timeout in seconds.

The Flutter app uses a stored local GGUF model when available. If no local model is installed, authenticated AI requests are sent to `/v1/ai/chat`; the server forwards them to the configured provider. The app never downloads a large model automatically.

The server intentionally does not expose PostgreSQL directly. Never commit server/.env.


## Trusted web search fallback

The AI uses imported curriculum PDFs first. Only when local curriculum retrieval returns no matching chunks does the tutor call `GET /v1/web/search`. The server uses the free Python `ddgs` metasearch library, with no search API key required, and can fall back across multiple public search backends. It then filters results to HTTPS hosts listed in `WEB_TRUSTED_DOMAINS` and attempts to extract the actual page text before passing evidence to the local AI. Search backends can be rate-limited or blocked, so the app reports an honest unavailable/no-match state rather than fabricating an answer. Keep the trusted-domain list intentionally narrow and review it before production deployment.
