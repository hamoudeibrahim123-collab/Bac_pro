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
    content = b"<html><body>content</body></html>"
    encoding = "utf-8"
    headers = {"content-type": "text/html; charset=utf-8"}

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc, traceback):
        return None

    def iter_bytes(self, chunk_size=None):
        yield self.content

    def raise_for_status(self):
        return None


class OversizedFakeResponse(FakeResponse):
    def iter_bytes(self, chunk_size=None):
        yield b"x" * 2_500_001


def fake_get(*args, **kwargs):
    return FakeResponse()


def fake_stream(*args, **kwargs):
    return FakeResponse()


def fake_extract(*args, **kwargs):
    return "محتوى تعليمي موثوق " * 40


def test_web_search_rejects_missing_query():
    client = TestClient(main.app)
    response = client.get("/v1/web/search")
    assert response.status_code == 400
    assert response.json()["detail"] == "QUERY_REQUIRED"


def test_web_search_filters_and_prioritizes_trusted_sources(monkeypatch):
    monkeypatch.setattr(main, "DDGS", FakeDDGS)
    monkeypatch.setattr(main, "httpx", type("HTTPX", (), {"get": staticmethod(fake_get), "stream": staticmethod(fake_stream)}))
    monkeypatch.setattr(main, "is_safe_web_host", lambda host: True)
    monkeypatch.setattr(main, "extract_web_text", fake_extract)

    client = TestClient(main.app)
    response = client.get("/v1/web/search", params={"q": "المعادلات", "count": 5})
    assert response.status_code == 200
    results = response.json()["results"]
    assert results
    assert results[0]["source"] == "moed.gov.sy"
    assert all("forum" not in item["url"] for item in results)
    assert all(not item["url"].startswith("http://") for item in results)


def test_web_search_rejects_oversized_streamed_page(monkeypatch):
    monkeypatch.setattr(main, "DDGS", FakeDDGS)
    monkeypatch.setattr(
        main,
        "httpx",
        type(
            "HTTPX",
            (),
            {
                "get": staticmethod(fake_get),
                "stream": staticmethod(lambda *args, **kwargs: OversizedFakeResponse()),
            },
        ),
    )
    monkeypatch.setattr(main, "is_safe_web_host", lambda host: True)
    monkeypatch.setattr(main, "extract_web_text", fake_extract)

    response = TestClient(main.app).get("/v1/web/search", params={"q": "المعادلات"})
    assert response.status_code == 200
    assert response.json()["results"] == []


def test_web_search_requires_public_resolved_host(monkeypatch):
    monkeypatch.setattr(main, "DDGS", FakeDDGS)
    monkeypatch.setattr(main, "httpx", type("HTTPX", (), {"get": staticmethod(fake_get), "stream": staticmethod(fake_stream)}))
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
    assert response.json()["detail"] == "QUERY_TOO_LONG"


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

        audits = client.get(
            "/v1/admin/login-audits",
            headers={"Authorization": f"Bearer {admin.json()['accessToken']}"},
        )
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



def test_safe_web_host_fails_closed_for_empty_dns_answer(monkeypatch):
    monkeypatch.setattr(main.socket, "getaddrinfo", lambda *args, **kwargs: [])
    assert main.is_safe_web_host("moed.gov.sy") is False


def test_safe_web_host_fails_closed_for_malformed_dns_address(monkeypatch):
    monkeypatch.setattr(
        main.socket,
        "getaddrinfo",
        lambda *args, **kwargs: [(None, None, None, None, ("not-an-ip", 443))],
    )
    assert main.is_safe_web_host("moed.gov.sy") is False


def test_safe_web_host_rejects_host_with_any_non_public_address(monkeypatch):
    monkeypatch.setattr(
        main.socket,
        "getaddrinfo",
        lambda *args, **kwargs: [
            (None, None, None, None, ("8.8.8.8", 443)),
            (None, None, None, None, ("127.0.0.1", 443)),
        ],
    )
    assert main.is_safe_web_host("moed.gov.sy") is False
