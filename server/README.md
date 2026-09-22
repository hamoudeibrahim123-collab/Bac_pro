# Bac Pro private API

This backend provides optional email/password accounts while the Flutter app remains offline-first.

Security:
- Argon2id password hashes only.
- Short-lived access JWTs.
- Rotating opaque refresh tokens stored only as SHA-256 hashes.
- Rate limiting and Helmet headers.
- Explicit CORS allow-list.
- Login/register/refresh/logout audit trail.
- HMAC-hashed IP addresses in audit logs instead of raw IPs.
- Configurable audit retention.
- Secrets only through environment variables.
- Intended to run behind HTTPS with a private PostgreSQL database.

Run PostgreSQL, apply schema.sql, configure .env, then npm install && npm start. Put an HTTPS reverse proxy in front of port 8080. The Flutter client can use --dart-define=BAC_PRO_API_URL=https://your-api.example or configure the URL in the app.