import server.app.main as main


class _NoCommitSession:
    def __init__(self):
        self.added = []
        self.commit_calls = 0

    def add(self, value):
        self.added.append(value)

    def commit(self):
        self.commit_calls += 1


def test_create_session_does_not_commit_its_callers_transaction():
    session = _NoCommitSession()
    user = main.User(
        id=42,
        email="transaction@example.com",
        password_hash="hash",
        email_verified=False,
    )

    response = main.create_session(session, user)

    assert response.user.id == 42
    assert response.refreshToken
    assert len(session.added) == 1
    assert session.commit_calls == 0


def test_refresh_token_rotation_rejects_reuse():
    from fastapi.testclient import TestClient

    if main.DATABASE_URL.startswith("sqlite"):
        main.Base.metadata.create_all(main.engine)

    with TestClient(main.app) as client:
        created = client.post(
            "/v1/auth/register",
            json={"email": "rotate@example.com", "password": "RotatePass123!"},
        )
        assert created.status_code == 201
        old_refresh = created.json()["refreshToken"]

        rotated = client.post(
            "/v1/auth/refresh",
            json={"refreshToken": old_refresh},
        )
        assert rotated.status_code == 200
        assert rotated.json()["refreshToken"] != old_refresh

        replay = client.post(
            "/v1/auth/refresh",
            json={"refreshToken": old_refresh},
        )
        assert replay.status_code == 401
        assert replay.json()["error"] == "UNAUTHORIZED"
