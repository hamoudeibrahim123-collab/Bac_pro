import os

os.environ.setdefault("DATABASE_URL", "sqlite:///./bac_pro_test.db")
os.environ.setdefault("JWT_SECRET", "test-secret-for-bac-pro-server-32-bytes")
os.environ.setdefault("ENFORCE_HTTPS", "false")
os.environ.setdefault("ALLOWED_HOSTS", "")
os.environ.setdefault("CORS_ORIGINS", "")

from fastapi.testclient import TestClient
import server.app.main as main


class FakeDDGS:
    def __init__(self, timeout=8):
        pass

    def text(self, *args, **kwargs):
        return [
            {"title": "Forum result", "href": "https://khanacademy.org/forum/topic", "body": "forum"},
            {"title": "Official result", "href": "https://moed.gov.sy/lesson", "body": "snippet"},
            {"title": "HTTP result", "href": "http://moed.gov.sy/lesson2", "body": "http"},
            {"title": "Trusted result", "href": "https://khanacademy.org/lesson", "body": "snippet"},
        ]


class FakeResponse:
    status_code = 200
    content = b"<html><body>content</body></html>"
    text = "<html><body><main><h1>درس الرياضيات</h1><p>هذه فقرة تعليمية موثوقة تحتوي على معلومات كافية للاختبار.</p></main></body></html>"
    headers = {"content-type": "text/html; charset=utf-8"}

    def raise_for_status(self):
        return None


def fake_get(*args, **kwargs):
    return FakeResponse()


def fake_extract(*args, **kwargs):
    return "محتوى تعليمي موثوق " * 40


def test_module_test_database_is_initialized_for_sqlite():
    if main.DATABASE_URL.startswith("sqlite"):
        main.Base.metadata.create_all(main.engine)


def test_web_search_rejects_missing_query():
    client = TestClient(main.app)
    response = client.get("/v1/web/search")
    assert response.status_code == 400
    assert response.json()["error"] == "QUERY_REQUIRED"


def test_web_search_filters_and_prioritizes_trusted_sources(monkeypatch):
    monkeypatch.setattr(main, "DDGS", FakeDDGS)
    monkeypatch.setattr(main, "_fetch_pinned_web_page", lambda url: (
        200,
        {"content-type": "text/html; charset=utf-8"},
        FakeResponse.content,
    ))
    monkeypatch.setattr(main, "is_safe_web_host", lambda host: host == "moed.gov.sy")
    monkeypatch.setattr(main, "extract_web_text", fake_extract)

    client = TestClient(main.app)
    response = client.get("/v1/web/search", params={"q": "المعادلات", "count": 5})
    assert response.status_code == 200
    results = response.json()["results"]
    assert results
    assert results[0]["source"] == "moed.gov.sy"
    assert all("forum" not in item["url"] for item in results)
    assert all(not item["url"].startswith("http://") for item in results)


def test_web_search_requires_public_resolved_host(monkeypatch):
    monkeypatch.setattr(main, "DDGS", FakeDDGS)
    monkeypatch.setattr(main, "_fetch_pinned_web_page", lambda url: (
        200,
        {"content-type": "text/html; charset=utf-8"},
        FakeResponse.content,
    ))
    monkeypatch.setattr(main, "is_safe_web_host", lambda host: host == "moed.gov.sy")
    monkeypatch.setattr(main, "extract_web_text", fake_extract)

    client = TestClient(main.app)
    response = client.get("/v1/web/search", params={"q": "المنهاج", "count": 5})
    assert response.status_code == 200
    results = response.json()["results"]
    assert all(item["source"] == "moed.gov.sy" for item in results)


def test_web_search_rejects_long_query():
    client = TestClient(main.app)
    response = client.get("/v1/web/search", params={"q": "x" * 501})
    assert response.status_code == 400
    assert response.json()["error"] == "QUERY_TOO_LONG"


def test_postgres_startup_and_health(monkeypatch):
    if not main.DATABASE_URL.startswith("postgresql"):
        return
    with TestClient(main.app) as client:
        response = client.get("/health")
        assert response.status_code == 200
        assert response.json()["status"] == "ok"


def test_admin_can_suspend_user_and_revoke_access():
    main.ADMIN_EMAILS = {"admin@example.com"}
    with TestClient(main.app) as client:
        admin = client.post("/v1/auth/register", json={"email": "admin@example.com", "password": "AdminPass123!"})
        assert admin.status_code == 201, admin.text

        user = client.post("/v1/auth/register", json={"email": "student@example.com", "password": "StudentPass123!"})
        assert user.status_code == 201, user.text
        user_id = user.json()["user"]["id"]

        response = client.post(
            f"/v1/admin/users/{user_id}/suspend",
            headers={"Authorization": f"Bearer {admin.json()['accessToken']}"},
            json={"reason": "test suspension"},
        )
        assert response.status_code == 200
        assert response.json()["disabled"] is True
        assert response.json()["suspendedReason"] == "test suspension"

        blocked = client.get(
            "/v1/auth/me",
            headers={"Authorization": f"Bearer {user.json()['accessToken']}"},
        )
        assert blocked.status_code == 401

        audits = client.get("/v1/admin/login-audits", headers={"Authorization": f"Bearer {admin.json()['accessToken']}"})
        assert audits.status_code == 200
        assert any(item["result"] == "admin_suspend" for item in audits.json())


def test_last_seen_is_recorded_for_authenticated_user():
    with TestClient(main.app) as client:
        response = client.post("/v1/auth/register", json={"email": "seen@example.com", "password": "SeenPass123!"})
        assert response.status_code == 201, response.text
        token = response.json()["accessToken"]

        me = client.get("/v1/auth/me", headers={"Authorization": f"Bearer {token}"})
        assert me.status_code == 200

        with main.SessionLocal() as session:
            user = session.scalar(main.select(main.User).where(main.User.email == "seen@example.com"))
            assert user is not None
            assert user.last_seen_at is not None


def test_audit_ip_hash_is_available_when_enabled():
    previous = main.AUDIT_COLLECT_IP
    main.AUDIT_COLLECT_IP = True
    try:
        with TestClient(main.app) as client:
            response = client.post(
                "/v1/auth/register",
                json={"email": "audit-ip@example.com", "password": "AuditPass123!"},
            )
            assert response.status_code == 201, response.text
            with main.SessionLocal() as session:
                row = session.scalar(
                    main.select(main.LoginAudit)
                    .where(main.LoginAudit.email == "audit-ip@example.com")
                    .order_by(main.LoginAudit.id.desc())
                )
                assert row is not None
                assert row.ip_hash
    finally:
        main.AUDIT_COLLECT_IP = previous


def test_validation_errors_use_canonical_error_contract():
    client = TestClient(main.app)
    response = client.post("/v1/auth/register", json={"email": "not-an-email", "password": "short"})
    assert response.status_code == 422
    body = response.json()
    assert body["error"] == "VALIDATION_ERROR"
    assert isinstance(body["message"], str)

def test_error_responses_preserve_request_id():
    client = TestClient(main.app)
    response = client.get("/v1/web/search", headers={"x-request-id": "ci-request-123"})
    assert response.status_code == 400
    assert response.headers["x-request-id"] == "ci-request-123"
    assert response.json()["error"] == "QUERY_REQUIRED"

def test_web_search_rejects_unvalidated_redirect(monkeypatch):
    class RedirectDDGS:
        def __init__(self, timeout=8):
            pass

        def text(self, *args, **kwargs):
            return [
                {
                    "title": "Redirecting result",
                    "href": "https://moed.gov.sy/redirect",
                    "body": "redirect",
                }
            ]

    class RedirectResponse:
        status_code = 302
        content = b""
        text = ""
        headers = {"content-type": "text/html", "location": "https://example.com/"}

        def raise_for_status(self):
            return None

    monkeypatch.setattr(main, "DDGS", RedirectDDGS)
    monkeypatch.setattr(
        main,
        "httpx",
        type("HTTPX", (), {"get": staticmethod(lambda *args, **kwargs: RedirectResponse())}),
    )
    monkeypatch.setattr(main, "is_safe_web_host", lambda host: True)

    client = TestClient(main.app)
    response = client.get("/v1/web/search", params={"q": "redirect", "count": 5})
    assert response.status_code == 200
    assert response.json()["results"] == []


def test_public_addresses_reject_private_dns_answer(monkeypatch):
    monkeypatch.setattr(
        main.socket,
        "getaddrinfo",
        lambda *args, **kwargs: [
            (2, 1, 6, "", ("127.0.0.1", 443)),
        ],
    )
    assert main.is_safe_web_host("example.com") is False


def test_public_addresses_reject_mixed_public_and_private_dns_answers(monkeypatch):
    monkeypatch.setattr(
        main.socket,
        "getaddrinfo",
        lambda *args, **kwargs: [
            (2, 1, 6, "", ("93.184.216.34", 443)),
            (10, 1, 6, "", ("2001:db8::10", 443)),
        ],
    )
    assert main.is_safe_web_host("example.com") is False


def test_pinned_fetch_uses_resolved_ip_without_proxy(monkeypatch):
    seen = {}

    class FakeConnection:
        def __init__(self, host, resolved_ip, *, context, timeout):
            seen["host"] = host
            seen["resolved_ip"] = resolved_ip
            seen["timeout"] = timeout

        def request(self, method, path, headers):
            seen["request"] = (method, path, headers)

        def getresponse(self):
            class Response:
                status = 200

                def getheader(self, name):
                    return "0" if name == "Content-Length" else "text/html"

                def getheaders(self):
                    return [("content-type", "text/html; charset=utf-8")]

                def read(self, size):
                    return b"<html></html>"

            return Response()

        def close(self):
            pass

    monkeypatch.setattr(
        main,
        "_public_addresses",
        lambda host: ("93.184.216.34",),
    )
    monkeypatch.setattr(main, "_PinnedHTTPSConnection", FakeConnection)

    status, headers, body = main._fetch_pinned_web_page(
        "https://example.com/lesson?q=test"
    )
    assert status == 200
    assert headers["content-type"].startswith("text/html")
    assert body == b"<html></html>"
    assert seen["host"] == "example.com"
    assert seen["resolved_ip"] == "93.184.216.34"
    assert seen["request"][2]["Host"] == "example.com"

def test_google_login_verifies_issuer_and_email(monkeypatch):
    previous_client_id = main.GOOGLE_CLIENT_ID
    main.GOOGLE_CLIENT_ID = "test-web-client.apps.googleusercontent.com"
    try:
        monkeypatch.setattr(
            main.id_token,
            "verify_oauth2_token",
            lambda token, request, audience: {
                "iss": "https://accounts.google.com",
                "sub": "google-sub-123",
                "email": "google@example.com",
                "email_verified": True,
            },
        )
        with TestClient(main.app) as client:
            response = client.post("/v1/auth/google", json={"idToken": "g" * 100})
            assert response.status_code == 200, response.text
            assert response.json()["user"]["email"] == "google@example.com"
    finally:
        main.GOOGLE_CLIENT_ID = previous_client_id


def test_google_login_rejects_unverified_identity(monkeypatch):
    previous_client_id = main.GOOGLE_CLIENT_ID
    main.GOOGLE_CLIENT_ID = "test-web-client.apps.googleusercontent.com"
    try:
        monkeypatch.setattr(
            main.id_token,
            "verify_oauth2_token",
            lambda token, request, audience: {
                "iss": "https://accounts.google.com",
                "sub": "google-sub-unverified",
                "email": "unverified@example.com",
                "email_verified": False,
            },
        )
        with TestClient(main.app) as client:
            response = client.post("/v1/auth/google", json={"idToken": "g" * 100})
            assert response.status_code == 401
            assert response.json()["error"] == "INVALID_GOOGLE_IDENTITY"
    finally:
        main.GOOGLE_CLIENT_ID = previous_client_id
