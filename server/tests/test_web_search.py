import os
from concurrent.futures import ThreadPoolExecutor
from threading import Barrier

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
            {"title": "Nonstandard port", "href": "https://moed.gov.sy:8443/lesson", "body": "snippet"},
            {"title": "Embedded credentials", "href": "https://user:pass@moed.gov.sy/lesson", "body": "snippet"},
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


class FakePool:
    _network_backend = None


class FakeTransport:
    def __init__(self, **kwargs):
        self._pool = FakePool()


def fake_safe_resolver(host):
    return ("8.8.8.8",) if host == "moed.gov.sy" else None


def fake_extract(*args, **kwargs):
    return "محتوى تعليمي موثوق " * 40


def test_web_search_rejects_missing_query():
    client = TestClient(main.app)
    response = client.get("/v1/web/search")
    assert response.status_code == 400
    assert response.json()["detail"] == "QUERY_REQUIRED"


def test_web_search_filters_and_prioritizes_trusted_sources(monkeypatch):
    monkeypatch.setattr(main, "DDGS", FakeDDGS)
    monkeypatch.setattr(main, "httpx", type("HTTPX", (), {"get": staticmethod(fake_get), "stream": staticmethod(fake_stream), "HTTPTransport": FakeTransport}))
    monkeypatch.setattr(main, "resolve_safe_web_host", fake_safe_resolver)
    monkeypatch.setattr(main, "extract_web_text", fake_extract)

    client = TestClient(main.app)
    response = client.get("/v1/web/search", params={"q": "المعادلات", "count": 5})
    assert response.status_code == 200
    results = response.json()["results"]
    assert results
    assert results[0]["source"] == "moed.gov.sy"
    assert all("forum" not in item["url"] for item in results)
    assert all(not item["url"].startswith("http://") for item in results)
    assert all(":8443" not in item["url"] for item in results)
    assert all(
        "@" not in item["url"].split("://", 1)[1].split("/", 1)[0]
        for item in results
    )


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
                "HTTPTransport": FakeTransport,
            },
        ),
    )
    monkeypatch.setattr(main, "resolve_safe_web_host", fake_safe_resolver)
    monkeypatch.setattr(main, "extract_web_text", fake_extract)

    response = TestClient(main.app).get("/v1/web/search", params={"q": "المعادلات"})
    assert response.status_code == 200
    assert response.json()["results"] == []


def test_web_search_requires_public_resolved_host(monkeypatch):
    monkeypatch.setattr(main, "DDGS", FakeDDGS)
    monkeypatch.setattr(main, "httpx", type("HTTPX", (), {"get": staticmethod(fake_get), "stream": staticmethod(fake_stream), "HTTPTransport": FakeTransport}))
    monkeypatch.setattr(main, "resolve_safe_web_host", fake_safe_resolver)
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


def test_refresh_token_rotation_rejects_reuse(monkeypatch):
    monkeypatch.setattr(main.limiter, "enabled", False)
    with TestClient(main.app) as client:
        registered = client.post(
            "/v1/auth/register",
            json={"email": "rotation@example.com", "password": "RotationPass123!"},
        )
        assert registered.status_code == 201, registered.text
        old_refresh = registered.json()["refreshToken"]

        rotated = client.post(
            "/v1/auth/refresh",
            json={"refreshToken": old_refresh},
        )
        assert rotated.status_code == 200, rotated.text
        new_refresh = rotated.json()["refreshToken"]
        assert new_refresh != old_refresh

        replay = client.post(
            "/v1/auth/refresh",
            json={"refreshToken": old_refresh},
        )
        assert replay.status_code == 401
        assert replay.json()["detail"] == "UNAUTHORIZED"

        with main.SessionLocal() as session:
            old_row = session.scalar(
                main.select(main.RefreshToken).where(
                    main.RefreshToken.token_hash == main.hash_refresh(old_refresh)
                )
            )
            new_row = session.scalar(
                main.select(main.RefreshToken).where(
                    main.RefreshToken.token_hash == main.hash_refresh(new_refresh)
                )
            )
            assert old_row is not None
            assert old_row.revoked_at is not None
            assert new_row is not None
            assert new_row.revoked_at is None


def test_suspension_revokes_existing_refresh_tokens(monkeypatch):
    monkeypatch.setattr(main.limiter, "enabled", False)
    main.ADMIN_EMAILS = {"refresh-admin@example.com"}
    with TestClient(main.app) as client:
        admin = client.post(
            "/v1/auth/register",
            json={"email": "refresh-admin@example.com", "password": "AdminPass123!"},
        )
        student = client.post(
            "/v1/auth/register",
            json={"email": "suspend-refresh@example.com", "password": "StudentPass123!"},
        )
        assert admin.status_code == 201, admin.text
        assert student.status_code == 201, student.text
        student_data = student.json()

        suspended = client.post(
            f"/v1/admin/users/{student_data['user']['id']}/suspend",
            headers={"Authorization": f"Bearer {admin.json()['accessToken']}"},
            json={"reason": "security test"},
        )
        assert suspended.status_code == 200, suspended.text

        refresh = client.post(
            "/v1/auth/refresh",
            json={"refreshToken": student_data["refreshToken"]},
        )
        assert refresh.status_code == 401



def test_concurrent_refresh_requests_rotate_token_only_once(monkeypatch):
    if not main.DATABASE_URL.startswith("postgresql"):
        return

    monkeypatch.setattr(main.limiter, "enabled", False)
    with TestClient(main.app) as client:
        registered = client.post(
            "/v1/auth/register",
            json={
                "email": "concurrent-refresh@example.com",
                "password": "ConcurrentPass123!",
            },
        )
        assert registered.status_code == 201, registered.text
        old_refresh = registered.json()["refreshToken"]
        barrier = Barrier(2)

        def rotate():
            barrier.wait(timeout=5)
            return client.post(
                "/v1/auth/refresh",
                json={"refreshToken": old_refresh},
            )

        with ThreadPoolExecutor(max_workers=2) as executor:
            responses = list(executor.map(lambda _: rotate(), range(2)))

        assert sorted(response.status_code for response in responses) == [200, 401]
        with main.SessionLocal() as session:
            user = session.scalar(
                main.select(main.User).where(
                    main.User.email == "concurrent-refresh@example.com"
                )
            )
            assert user is not None
            active_tokens = session.scalars(
                main.select(main.RefreshToken).where(
                    main.RefreshToken.user_id == user.id,
                    main.RefreshToken.revoked_at.is_(None),
                )
            ).all()
            assert len(active_tokens) == 1



def test_pinned_backend_connects_to_resolved_ip_not_hostname(monkeypatch):
    connected = []

    class FakeSocket:
        def __init__(self, family, sock_type):
            self.family = family

        def settimeout(self, timeout):
            pass

        def setsockopt(self, *option):
            pass

        def connect(self, address):
            connected.append(address)

        def close(self):
            pass

    monkeypatch.setattr(main.socket, "socket", FakeSocket)
    monkeypatch.setattr(main, "SyncStream", lambda sock: sock)
    backend = main.PinnedNetworkBackend(("8.8.8.8",))
    backend.connect_tcp("moed.gov.sy", 443, timeout=3)
    assert connected == [("8.8.8.8", 443)]
