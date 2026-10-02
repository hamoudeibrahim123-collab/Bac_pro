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
