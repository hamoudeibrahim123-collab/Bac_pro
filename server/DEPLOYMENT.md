# Bac Pro production deployment

## Architecture

Internet -> HTTPS reverse proxy -> `127.0.0.1:8000` -> FastAPI -> private PostgreSQL.

The PostgreSQL container is never published to the Internet. The API container runs as a non-root user and only exposes localhost on the host.

## 1. Server prerequisites

- Linux VPS with Docker Engine + Compose v2.
- A DNS name such as `api.example.com` pointing to the VPS.
- Firewall: allow TCP 22 only from your administration network when possible, TCP 80/443 publicly, and deny 5432 publicly.
- Do not expose port 8000 publicly.

## 2. Configure the API

Copy `server/.env.example` to `server/.env` and replace every `CHANGE_ME`/placeholder.

Generate secrets with a cryptographically secure generator, for example:

```bash
openssl rand -base64 48
```

Set:

- `POSTGRES_PASSWORD`: unique long random value.
- `JWT_SECRET`: unique random value of at least 32 bytes.
- `AUDIT_IP_SECRET`: a different random value.
- `ALLOWED_HOSTS=api.example.com`.
- `CORS_ORIGINS`: only the actual web origins if a web client exists; an Android-only client normally does not need CORS.
- `GOOGLE_CLIENT_ID`: the Google Web OAuth client ID, not a client secret.
- `ADMIN_EMAILS`: only administrator accounts.
- `ENFORCE_HTTPS=true`.

Keep `server/.env` outside Git. Never put production secrets in the repository.

## 3. HTTPS reverse proxy

Use Caddy, Nginx, or another maintained reverse proxy to terminate TLS and proxy to:

```
http://127.0.0.1:8000
```

The reverse proxy must send:

```
X-Forwarded-Proto: https
```

Caddy example:

```
api.example.com {
    reverse_proxy 127.0.0.1:8000
}
```

Caddy can obtain and renew the public TLS certificate automatically when DNS and ports 80/443 are correct.

## 4. Start the API

From the repository:

```bash
cd server
docker compose up -d --build
docker compose ps
curl -fsS http://127.0.0.1:8000/health
```

Expected health response:

```json
{"status":"ok","service":"bac-pro-api"}
```

Then test through the public HTTPS endpoint:

```curl
curl -fsS https://api.example.com/health
```

## 5. Database backups

The database lives in the named Docker volume `bacpro_pg`. A volume is not a backup.

Create encrypted/off-host PostgreSQL dumps on a schedule. Keep multiple generations and periodically perform a restore test. Never store only backups on the same VPS.

Example dump:

```bash
docker compose exec -T db pg_dump -U bacpro -d bacpro | gzip > bacpro-$(date +%F-%H%M).sql.gz
```

Move the resulting backup to separate storage immediately and protect it with encryption/access controls.

## 6. Free web retrieval

The API supports two free paths:

1. Optional self-hosted SearXNG through `SEARXNG_URL`.
2. DDGS fallback when SearXNG is absent/unavailable.

Only HTTPS result URLs matching the configured trusted domains are accepted. Private/non-global resolved addresses, suspicious paths, non-HTML pages, oversized pages, and low-content pages are rejected.

For production, keep the trusted-domain list deliberately small and review it when adding new educational sources.

## 7. Android release

Create a permanent release keystore and keep the private keystore only in your secure secret storage.

Configure GitHub Actions secrets:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

Configure repository variables:

- `BAC_PRO_API_URL=https://api.example.com`
- `GOOGLE_WEB_CLIENT_ID=<web OAuth client ID>`

The Gradle release build now refuses to fall back to the Android debug certificate.

The CI workflow also verifies the APK with `apksigner` and rejects a debug-signed release artifact.

## 8. Google Sign-In

Create the Google OAuth clients required by the Android and backend flows.

- Backend verifies the Web OAuth client ID.
- Android uses its Android OAuth configuration.
- The Android package must remain `com.example.bac_pro`.
- Register the release certificate SHA-1 with the Android OAuth client.

Do not put a Google client secret in the Flutter application.

## 9. Operational checks

Before calling the deployment production-ready:

- `/health` succeeds through HTTPS.
- PostgreSQL is not publicly reachable.
- API returns 426 for non-HTTPS traffic when HTTPS enforcement is enabled.
- Register/login/refresh/logout work.
- Google login works with the real Web client ID.
- Web search returns only configured trusted sources.
- Imported curriculum remains the first retrieval layer.
- Local AI answers only from supplied local/web evidence.
- A backup can be restored into a clean PostgreSQL instance.
- Release APK is signed by the intended release certificate.
- The release APK contains the production API URL.
- No production secret appears in Git history or CI logs.


## Managed PostgreSQL (Supabase)

For a no-server-management deployment, use a managed PostgreSQL provider such as Supabase. Keep FastAPI as the only public application layer; never expose PostgreSQL directly to the Android app.

Set the API's `DATABASE_URL` to the provider's PostgreSQL connection string. Do not commit it to Git.

Before the first production start, run `alembic -c server/alembic.ini upgrade head`. Alembic is the single authoritative schema migration mechanism. The API container runs the same migration command before starting Uvicorn; schema changes are never performed from application startup code.

The identity layer now supports:
- users with active/suspended state;
- access + rotating refresh sessions;
- explicit logout;
- login success/failure audit events;
- administrator-visible recent login audits;
- last-seen timestamps (updated at most once per five minutes per authenticated user);
- administrator session revocation;
- administrator account suspension/resume, which also revokes the user's refresh sessions.

The server does not claim that force-closing the Android app is an exact logout event. `last_seen_at` is an activity signal, while an explicit logout is recorded as a logout event.

For zero-cost operation, keep the Android app's local SQLite/Drift path independent of this service. If the API is unavailable, offline study features continue to work.
