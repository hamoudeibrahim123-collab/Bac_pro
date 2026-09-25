import os

os.environ.setdefault("DATABASE_URL", "sqlite:///./bac_pro_test.db")
os.environ.setdefault("JWT_SECRET", "test-secret-for-bac-pro-server-32-bytes")
os.environ.setdefault("ENFORCE_HTTPS", "false")
os.environ.setdefault("ALLOWED_HOSTS", "")
os.environ.setdefault("CORS_ORIGINS", "")

from fastapi.testclient import TestClient
import server.app.main as main


class FakeAIResponse:
    status_code = 200

    def json(self):
        return {
            "choices": [
                {
                    "message": {
                        "content": "إجابة تجريبية من المزوّد السحابي.",
                    }
                }
            ]
        }


class FakeAsyncClient:
    def __init__(self, *args, **kwargs):
        self.calls = []

    async def __aenter__(self):
        return self

    async def __aexit__(self, exc_type, exc, tb):
        return False

    async def post(self, endpoint, json, headers):
        self.calls.append((endpoint, json, headers))
        return FakeAIResponse()


def test_cloud_ai_requires_configuration():
    previous_base = main.AI_API_BASE_URL
    previous_model = main.AI_MODEL
    main.AI_API_BASE_URL = ""
    main.AI_MODEL = ""
    try:
        with TestClient(main.app) as client:
            user = client.post(
                "/v1/auth/register",
                json={"email": "ai-config@example.com", "password": "AiConfig123!"},
            )
            assert user.status_code == 201
            response = client.post(
                "/v1/ai/chat",
                headers={"Authorization": f"Bearer {user.json()['accessToken']}"},
                json={"user": "اشرح لي القاعدة."},
            )
            assert response.status_code == 503
            assert response.json()["detail"] == "AI_NOT_CONFIGURED"
    finally:
        main.AI_API_BASE_URL = previous_base
        main.AI_MODEL = previous_model


def test_cloud_ai_uses_configured_provider_without_exposing_key(monkeypatch):
    monkeypatch.setattr(main, "AI_API_BASE_URL", "https://ai.example.com/v1")
    monkeypatch.setattr(main, "AI_MODEL", "test-model")
    monkeypatch.setattr(main, "AI_API_KEY", "server-secret")
    monkeypatch.setattr(main.httpx, "AsyncClient", FakeAsyncClient)

    with TestClient(main.app) as client:
        user = client.post(
            "/v1/auth/register",
            json={"email": "ai-provider@example.com", "password": "AiProvider123!"},
        )
        assert user.status_code == 201
        response = client.post(
            "/v1/ai/chat",
            headers={"Authorization": f"Bearer {user.json()['accessToken']}"},
            json={
                "system": "أنت مدرس.",
                "user": "اشرح لي قاعدة.",
                "maxTokens": 300,
                "temperature": 0.1,
            },
        )

        assert response.status_code == 200
        assert response.json()["content"] == "إجابة تجريبية من المزوّد السحابي."
        assert response.json()["model"] == "test-model"
