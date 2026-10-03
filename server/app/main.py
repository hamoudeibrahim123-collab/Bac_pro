import hashlib
import http.client
import ssl
import hmac
import asyncio
import logging
import time
import os
import secrets
import ipaddress
import socket
import urllib.parse
from datetime import datetime, timedelta, timezone

from ddgs import DDGS
import httpx
from trafilatura import extract as extract_web_text
import jwt
from argon2 import PasswordHasher
from argon2.exceptions import VerificationError, VerifyMismatchError
from fastapi import Depends, FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse, Response
from fastapi.exceptions import RequestValidationError
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from google.oauth2 import id_token
from google.auth.transport import requests as google_requests
from pydantic import BaseModel, EmailStr, Field
from slowapi import Limiter, _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from slowapi.util import get_remote_address
from sqlalchemy import DateTime, Integer, String, create_engine, select, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import DeclarativeBase, Mapped, Session, mapped_column, sessionmaker

DATABASE_URL = os.environ["DATABASE_URL"]
JWT_SECRET = os.environ["JWT_SECRET"]
if len(JWT_SECRET) < 32:
    raise RuntimeError("JWT_SECRET must be at least 32 characters")
def bounded_int_env(name: str, default: int, minimum: int, maximum: int) -> int:
    try:
        value = int(os.getenv(name, str(default)))
    except ValueError as exc:
        raise RuntimeError(f"{name} must be an integer") from exc
    if not minimum <= value <= maximum:
        raise RuntimeError(f"{name} must be between {minimum} and {maximum}")
    return value

ACCESS_TOKEN_MINUTES = bounded_int_env("ACCESS_TOKEN_MINUTES", 15, 5, 120)
REFRESH_TOKEN_DAYS = bounded_int_env("REFRESH_TOKEN_DAYS", 30, 1, 365)
AUDIT_RETENTION_DAYS = bounded_int_env("AUDIT_RETENTION_DAYS", 90, 7, 3650)
AUDIT_IP_SECRET = os.getenv("AUDIT_IP_SECRET", JWT_SECRET)
AUDIT_COLLECT_IP = os.getenv("AUDIT_COLLECT_IP", "false").lower() == "true"
ADMIN_EMAILS = {x.strip().lower() for x in os.getenv("ADMIN_EMAILS", "").split(",") if x.strip()}
ENFORCE_HTTPS = os.getenv("ENFORCE_HTTPS", "true").lower() == "true"
ALLOWED_HOSTS = [x.strip().lower() for x in os.getenv("ALLOWED_HOSTS", "").split(",") if x.strip()]
CORS_ORIGINS = [x.strip() for x in os.getenv("CORS_ORIGINS", "").split(",") if x.strip()]
GOOGLE_CLIENT_ID = os.getenv("GOOGLE_CLIENT_ID", "").strip()
WEB_TRUSTED_DOMAINS = tuple(x.strip().lower().lstrip("*.").lstrip(".") for x in os.getenv("WEB_TRUSTED_DOMAINS", "moed.gov.sy,gov.sy,unesco.org,who.int,un.org,khanacademy.org,britannica.com").split(",") if x.strip())
WEB_OFFICIAL_DOMAINS = tuple(x.strip().lower().lstrip("*.").lstrip(".") for x in os.getenv("WEB_OFFICIAL_DOMAINS", "moed.gov.sy,gov.sy").split(",") if x.strip())
WEB_EDUCATIONAL_DOMAINS = tuple(x.strip().lower().lstrip("*.").lstrip(".") for x in os.getenv("WEB_EDUCATIONAL_DOMAINS", "unesco.org,who.int,un.org,khanacademy.org,britannica.com").split(",") if x.strip())

def _public_addresses(host: str) -> tuple[str, ...]:
    try:
        addresses = tuple(
            dict.fromkeys(
                item[4][0]
                for item in socket.getaddrinfo(
                    host,
                    443,
                    type=socket.SOCK_STREAM,
                )
            )
        )
    except OSError:
        return ()
    for address in addresses:
        if not ipaddress.ip_address(address).is_global:
            return ()
    return addresses


def is_safe_web_host(host: str) -> bool:
    return bool(_public_addresses(host))


class _PinnedHTTPSConnection(http.client.HTTPSConnection):
    def __init__(
        self,
        host: str,
        resolved_ip: str,
        *,
        context: ssl.SSLContext,
        timeout: float,
    ) -> None:
        super().__init__(resolved_ip, 443, context=context, timeout=timeout)
        self._tls_server_hostname = host

    def connect(self) -> None:
        sock = socket.create_connection((self.host, self.port), self.timeout)
        self.sock = self._context.wrap_socket(
            sock,
            server_hostname=self._tls_server_hostname,
        )


def _fetch_pinned_web_page(url: str, *, max_bytes: int = 2_500_000):
    parsed = urllib.parse.urlparse(url)
    host = (parsed.hostname or "").lower()
    if parsed.scheme != "https" or not host:
        raise ValueError("unsafe_url")
    addresses = _public_addresses(host)
    if not addresses:
        raise ValueError("unsafe_host")

    path = urllib.parse.urlunparse(
        ("", "", parsed.path or "/", parsed.params, parsed.query, "")
    )
    context = ssl.create_default_context()
    last_error: Exception | None = None
    for resolved_ip in addresses:
        connection = _PinnedHTTPSConnection(
            host,
            resolved_ip,
            context=context,
            timeout=8,
        )
        try:
            connection.request(
                "GET",
                path,
                headers={
                    "Host": host,
                    "Accept": "text/html,application/xhtml+xml",
                    "Accept-Encoding": "identity",
                    "User-Agent": "BacPro/1.0 (+educational-research)",
                },
            )
            response = connection.getresponse()
            if 300 <= response.status < 400:
                return response.status, dict(response.getheaders()), b""
            content_length = response.getheader("Content-Length")
            if content_length is not None:
                try:
                    declared_length = int(content_length)
                except ValueError:
                    return response.status, dict(response.getheaders()), b""
                if declared_length < 0 or declared_length > max_bytes:
                    return response.status, dict(response.getheaders()), b""
            body = response.read(max_bytes + 1)
            if len(body) > max_bytes:
                return response.status, dict(response.getheaders()), b""
            return response.status, dict(response.getheaders()), body
        except (OSError, http.client.HTTPException) as exc:
            last_error = exc
        finally:
            connection.close()
    if last_error is not None:
        raise last_error
    raise OSError("web_fetch_failed")


def _decode_web_body(body: bytes, content_type: str) -> str:
    charset = "utf-8"
    marker = "charset="
    lower = content_type.lower()
    if marker in lower:
        charset = lower.split(marker, 1)[1].split(";", 1)[0].strip(" \\t\"'")
    try:
        return body.decode(charset, errors="replace")
    except LookupError:
        return body.decode("utf-8", errors="replace")

SEARXNG_URL = os.getenv("SEARXNG_URL", "").strip().rstrip("/")
logger = logging.getLogger("bac_pro.api")

engine = create_engine(DATABASE_URL, pool_pre_ping=True, pool_recycle=1800)
SessionLocal = sessionmaker(bind=engine, expire_on_commit=False)
password_hasher = PasswordHasher(memory_cost=65536, time_cost=3, parallelism=1)
bearer = HTTPBearer(auto_error=False)
limiter = Limiter(key_func=get_remote_address, default_limits=["120/minute"])
app = FastAPI(title="Bac Pro API", version="1.3.1")
app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

@app.exception_handler(HTTPException)
async def http_exception_handler(request: Request, exc: HTTPException):
    code = exc.detail if isinstance(exc.detail, str) else "HTTP_ERROR"
    message = code
    response = JSONResponse(
        status_code=exc.status_code,
        content={"error": code, "message": message},
    )
    request_id = getattr(request.state, "request_id", None)
    if request_id:
        response.headers["X-Request-ID"] = request_id
    return response

@app.exception_handler(RequestValidationError)
async def validation_exception_handler(request: Request, exc: RequestValidationError):
    response = JSONResponse(
        status_code=422,
        content={"error": "VALIDATION_ERROR", "message": "Invalid request data."},
    )
    request_id = getattr(request.state, "request_id", None)
    if request_id:
        response.headers["X-Request-ID"] = request_id
    return response
app.add_middleware(CORSMiddleware, allow_origins=CORS_ORIGINS, allow_credentials=False, allow_methods=["GET", "POST"], allow_headers=["Authorization", "Content-Type"])

class Base(DeclarativeBase):
    pass

class User(Base):
    __tablename__ = "users"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    email: Mapped[str] = mapped_column(String(320), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(512))
    disabled: Mapped[bool] = mapped_column(default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc))
    last_login_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    google_sub: Mapped[str | None] = mapped_column(String(255), unique=True, index=True, nullable=True)
    email_verified: Mapped[bool] = mapped_column(default=False)
    last_seen_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True, index=True)
    suspended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    suspended_reason: Mapped[str | None] = mapped_column(String(500), nullable=True)

class RefreshToken(Base):
    __tablename__ = "refresh_tokens"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(Integer, index=True)
    token_hash: Mapped[str] = mapped_column(String(128), unique=True, index=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), index=True)
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc))
    last_used_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

class LoginAudit(Base):
    __tablename__ = "login_audits"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int | None] = mapped_column(Integer, index=True, nullable=True)
    email: Mapped[str] = mapped_column(String(320))
    occurred_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc), index=True)
    ip_hash: Mapped[str | None] = mapped_column(String(128), nullable=True)
    user_agent: Mapped[str | None] = mapped_column(String(512), nullable=True)
    app_version: Mapped[str | None] = mapped_column(String(64), nullable=True)
    result: Mapped[str] = mapped_column(String(32))

class CredentialsRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)

class LoginRequest(CredentialsRequest):
    app_version: str | None = Field(default=None, max_length=64)

class GoogleLoginRequest(BaseModel):
    idToken: str = Field(min_length=100, max_length=8192)

class RefreshRequest(BaseModel):
    refreshToken: str = Field(min_length=32, max_length=256)

class UserPayload(BaseModel):
    id: int
    email: EmailStr
    emailVerified: bool = False

class TokenResponse(BaseModel):
    accessToken: str
    refreshToken: str
    expiresIn: int
    user: UserPayload

class MeResponse(UserPayload):
    pass

class AdminUserResponse(BaseModel):
    id: int
    email: EmailStr
    disabled: bool
    emailVerified: bool
    createdAt: datetime
    lastLoginAt: datetime | None
    lastSeenAt: datetime | None
    suspendedAt: datetime | None
    suspendedReason: str | None

class AdminSessionResponse(BaseModel):
    id: int
    userId: int
    email: EmailStr
    createdAt: datetime
    expiresAt: datetime
    lastUsedAt: datetime | None
    revokedAt: datetime | None
    active: bool

class SuspendRequest(BaseModel):
    reason: str | None = Field(default=None, max_length=500)

class AuditResponse(BaseModel):
    occurred_at: datetime
    email: EmailStr
    result: str
    app_version: str | None
    ip_hash: str | None

class WebSearchResult(BaseModel):
    title: str
    url: str
    snippet: str
    source: str

class WebSearchResponse(BaseModel):
    results: list[WebSearchResult]
    trustedDomains: list[str]
    configured: bool

def db():
    with SessionLocal() as session:
        yield session

def now_utc() -> datetime:
    return datetime.now(timezone.utc)


def as_utc(value: datetime | None) -> datetime | None:
    if value is None:
        return None
    if value.tzinfo is None:
        return value.replace(tzinfo=timezone.utc)
    return value.astimezone(timezone.utc)

def normalize_email(value: str) -> str:
    return value.strip().lower()

def audit_ip(request: Request) -> str | None:
    if not AUDIT_COLLECT_IP:
        return None
    ip = request.client.host if request.client else None
    if not ip:
        return None
    return hmac.new(AUDIT_IP_SECRET.encode(), ip.encode(), hashlib.sha256).hexdigest()

def audit_event(session: Session, request: Request, *, event: str, user_id: int | None, email: str, app_version: str | None = None) -> None:
    session.add(LoginAudit(user_id=user_id, email=email, result=event, user_agent=None, app_version=app_version, ip_hash=audit_ip(request)))

def issue_access_token(user: User) -> str:
    now = now_utc()
    payload = {"sub": str(user.id), "email": user.email, "iat": now, "exp": now + timedelta(minutes=ACCESS_TOKEN_MINUTES), "iss": "bac-pro-api", "aud": "bac-pro-app"}
    return jwt.encode(payload, JWT_SECRET, algorithm="HS256")

def hash_refresh(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()

def create_session(session: Session, user: User) -> TokenResponse:
    refresh = secrets.token_urlsafe(48)
    session.add(
        RefreshToken(
            user_id=user.id,
            token_hash=hash_refresh(refresh),
            expires_at=now_utc() + timedelta(days=REFRESH_TOKEN_DAYS),
        )
    )
    return TokenResponse(
        accessToken=issue_access_token(user),
        refreshToken=refresh,
        expiresIn=ACCESS_TOKEN_MINUTES * 60,
        user=UserPayload(
            id=user.id,
            email=user.email,
            emailVerified=user.email_verified,
        ),
    )

def current_user(credentials: HTTPAuthorizationCredentials | None = Depends(bearer), session: Session = Depends(db)) -> User:
    if not credentials:
        raise HTTPException(status_code=401, detail="AUTHENTICATION_REQUIRED")
    try:
        payload = jwt.decode(credentials.credentials, JWT_SECRET, algorithms=["HS256"], issuer="bac-pro-api", audience="bac-pro-app")
        user_id = int(payload["sub"])
    except (jwt.PyJWTError, KeyError, ValueError):
        raise HTTPException(status_code=401, detail="INVALID_OR_EXPIRED_TOKEN")
    user = session.get(User, user_id)
    if not user or user.disabled or user.suspended_at is not None:
        raise HTTPException(status_code=401, detail="ACCOUNT_UNAVAILABLE")
    now = now_utc()
    last_seen_at = as_utc(user.last_seen_at)
    if last_seen_at is None or last_seen_at < now - timedelta(minutes=5):
        user.last_seen_at = now
        session.commit()
    return user

@app.middleware("http")
async def security_middleware(request: Request, call_next):
    started = time.perf_counter()
    request_id = request.headers.get("x-request-id", "").strip()
    if not request_id or len(request_id) > 64 or not request_id.replace("-", "").replace("_", "").isalnum():
        request_id = secrets.token_hex(16)
    request.state.request_id = request_id

    if ALLOWED_HOSTS:
        host = request.headers.get("host", "").split(":")[0].lower()
        if host not in set(ALLOWED_HOSTS):
            return Response(status_code=400, content="Invalid host", headers={"X-Request-ID": request_id})
    if ENFORCE_HTTPS and request.url.path != "/health" and request.headers.get("x-forwarded-proto", "").lower() != "https":
        return Response(status_code=426, content="HTTPS required", headers={"X-Request-ID": request_id})

    try:
        response = await call_next(request)
    except Exception:
        logger.exception(
            "request_failed request_id=%s method=%s path=%s",
            request_id,
            request.method,
            request.url.path,
        )
        raise

    duration_ms = (time.perf_counter() - started) * 1000
    logger.info(
        "request_completed request_id=%s method=%s path=%s status=%s duration_ms=%.1f",
        request_id,
        request.method,
        request.url.path,
        response.status_code,
        duration_ms,
    )
    response.headers["X-Request-ID"] = request_id
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Referrer-Policy"] = "no-referrer"
    response.headers["Cache-Control"] = "no-store"
    response.headers["Permissions-Policy"] = "camera=(), microphone=(), geolocation=()"
    response.headers["Content-Security-Policy"] = "default-src 'none'; frame-ancestors 'none'; base-uri 'none'"
    if request.url.scheme == "https":
        response.headers["Strict-Transport-Security"] = "max-age=31536000; includeSubDomains"
    return response

@app.get("/v1/web/search", response_model=WebSearchResponse)
@limiter.limit("20/minute")
async def web_search(request: Request, q: str = "", count: int = 5):
    query = q.strip()
    if not query:
        raise HTTPException(status_code=400, detail="QUERY_REQUIRED")
    if len(query) > 500:
        raise HTTPException(status_code=400, detail="QUERY_TOO_LONG")

    limit = max(1, min(count, 6))

    def domain_rank(host: str) -> tuple[int, int]:
        if any(host == d or host.endswith("." + d) for d in WEB_OFFICIAL_DOMAINS):
            return (0, len(host))
        if any(host == d or host.endswith("." + d) for d in WEB_EDUCATIONAL_DOMAINS):
            return (1, len(host))
        if any(host == d or host.endswith("." + d) for d in WEB_TRUSTED_DOMAINS):
            return (2, len(host))
        return (99, len(host))

    def search_and_extract() -> list[WebSearchResult]:
        rows = []
        if SEARXNG_URL:
            try:
                response = httpx.get(
                    f"{SEARXNG_URL}/search",
                    params={"q": query, "format": "json", "language": "ar", "safesearch": 1},
                    timeout=8,
                    follow_redirects=False,
                    trust_env=False,
                )
                response.raise_for_status()
                rows = response.json().get("results", [])
            except Exception:
                rows = []

        if not rows:
            try:
                rows = DDGS(timeout=8).text(
                    query,
                    region="xa-ar",
                    safesearch="moderate",
                    max_results=12,
                    backend="auto",
                )
            except Exception as exc:
                raise RuntimeError("search_failed") from exc

        results: list[WebSearchResult] = []
        seen: set[str] = set()
        for item in rows:
            url = str(item.get("href") or item.get("url") or "").strip()
            parsed = urllib.parse.urlparse(url)
            host = (parsed.hostname or "").lower()
            if parsed.scheme != "https" or not host:
                continue
            if not any(host == domain or host.endswith("." + domain) for domain in WEB_TRUSTED_DOMAINS):
                continue
            if not is_safe_web_host(host):
                continue
            path = (parsed.path or "").lower()
            blocked_markers = ("/ads/", "/advert", "/sponsored", "/forum", "/forums", "/comments", "/login", "/register")
            if any(marker in path for marker in blocked_markers):
                continue
            if url in seen:
                continue
            seen.add(url)
            title = str(item.get("title", "")).strip()[:300]
            snippet = str(item.get("body") or item.get("content") or "").strip()[:1000]
            try:
                status_code, headers, body = _fetch_pinned_web_page(url)
                if 300 <= status_code < 400:
                    logger.info(
                        "web_source_redirect_rejected request_id=%s host=%s",
                        getattr(request.state, "request_id", "unknown"),
                        host,
                    )
                    continue
                if status_code >= 400:
                    continue
                content_type = headers.get("content-type", "").lower()
                if "text/html" not in content_type:
                    continue
                if not body:
                    continue
                page_text = _decode_web_body(body, content_type)
                extracted = extract_web_text(
                    page_text,
                    url=url,
                    output_format="txt",
                    favor_precision=True,
                    include_comments=False,
                    include_tables=True,
                    target_language="ar",
                )
                extracted = " ".join(str(extracted or "").split())
                if len(extracted) >= 200:
                    snippet = extracted[:5000]
                else:
                    continue
            except Exception as exc:
                logger.warning(
                    "web_source_fetch_failed request_id=%s host=%s error=%s",
                    getattr(request.state, "request_id", "unknown"),
                    host,
                    type(exc).__name__,
                )
                continue
            if title and snippet:
                results.append(WebSearchResult(title=title, url=url, snippet=snippet, source=host))
        results.sort(key=lambda item: (domain_rank(item.source), -len(item.snippet)))
        return results[:limit]

    try:
        results = await asyncio.to_thread(search_and_extract)
    except RuntimeError:
        raise HTTPException(status_code=502, detail="WEB_SEARCH_UNAVAILABLE")
    return WebSearchResponse(
        results=results,
        trustedDomains=list(WEB_TRUSTED_DOMAINS),
        configured=True,
    )

@app.get("/health")
def health(session: Session = Depends(db)):
    try:
        session.execute(text("SELECT 1"))
    except Exception as exc:
        raise HTTPException(status_code=503, detail="DATABASE_UNAVAILABLE") from exc
    return {"status": "ok", "service": "bac-pro-api", "dependencies": {"database": "ok"}}

@app.post("/v1/auth/register", response_model=TokenResponse, status_code=201)
@limiter.limit("5/minute")
def register(request: Request, body: CredentialsRequest, session: Session = Depends(db)):
    email = normalize_email(str(body.email))
    if session.scalar(select(User).where(User.email == email)):
        raise HTTPException(status_code=409, detail="EMAIL_EXISTS")
    user = User(email=email, password_hash=password_hasher.hash(body.password))
    try:
        session.add(user)
        session.flush()
        audit_event(session, request, event="register", user_id=user.id, email=user.email)
        response = create_session(session, user)
        session.commit()
    except IntegrityError as exc:
        session.rollback()
        raise HTTPException(status_code=409, detail="EMAIL_EXISTS") from exc
    return response

@app.post("/v1/auth/login", response_model=TokenResponse)
@limiter.limit("8/minute")
def login(request: Request, body: LoginRequest, session: Session = Depends(db)):
    email = normalize_email(str(body.email))
    user = session.scalar(select(User).where(User.email == email))
    ok = False
    if user and not user.disabled and user.suspended_at is None:
        try:
            ok = password_hasher.verify(user.password_hash, body.password)
        except (VerifyMismatchError, VerificationError):
            ok = False
    if not ok:
        audit_event(session, request, event="login_failure", user_id=user.id if user else None, email=email, app_version=body.app_version)
        session.commit()
        raise HTTPException(status_code=401, detail="INVALID_LOGIN")
    if password_hasher.check_needs_rehash(user.password_hash):
        user.password_hash = password_hasher.hash(body.password)
    user.last_login_at = now_utc()
    user.last_seen_at = user.last_login_at
    audit_event(session, request, event="login_success", user_id=user.id, email=user.email, app_version=body.app_version)
    response = create_session(session, user)
    session.commit()
    return response

@app.post("/v1/auth/google", response_model=TokenResponse)
@limiter.limit("10/minute")
def google_login(request: Request, body: GoogleLoginRequest, session: Session = Depends(db)):
    if not GOOGLE_CLIENT_ID:
        raise HTTPException(status_code=503, detail="GOOGLE_SIGN_IN_NOT_CONFIGURED")
    try:
        info = id_token.verify_oauth2_token(body.idToken, google_requests.Request(), GOOGLE_CLIENT_ID)
    except Exception:
        raise HTTPException(status_code=401, detail="INVALID_GOOGLE_TOKEN")
    issuer = info.get("iss")
    email = normalize_email(str(info.get("email", "")))
    google_sub = str(info.get("sub", ""))
    if issuer not in {"accounts.google.com", "https://accounts.google.com"} or not email or not google_sub or info.get("email_verified") is not True:
        raise HTTPException(status_code=401, detail="INVALID_GOOGLE_IDENTITY")
    user = session.scalar(select(User).where(User.google_sub == google_sub))
    if user is None:
        user = session.scalar(select(User).where(User.email == email))
        if user is not None and user.google_sub not in (None, google_sub):
            raise HTTPException(status_code=409, detail="EMAIL_LINK_CONFLICT")
        if user is None:
            user = User(email=email, password_hash=password_hasher.hash(secrets.token_urlsafe(48)), google_sub=google_sub, email_verified=True)
            session.add(user)
            session.flush()
        else:
            user.google_sub = google_sub
            user.email_verified = True
    else:
        if user.email != email:
            raise HTTPException(status_code=401, detail="GOOGLE_IDENTITY_MISMATCH")
        user.email_verified = True
    if user.disabled or user.suspended_at is not None:
        raise HTTPException(status_code=401, detail="ACCOUNT_UNAVAILABLE")
    user.last_login_at = now_utc()
    user.last_seen_at = user.last_login_at
    audit_event(session, request, event="google_login_success", user_id=user.id, email=user.email)
    try:
        response = create_session(session, user)
        session.commit()
    except IntegrityError as exc:
        session.rollback()
        raise HTTPException(status_code=409, detail="GOOGLE_IDENTITY_CONFLICT") from exc
    return response

@app.post("/v1/auth/refresh", response_model=TokenResponse)
@limiter.limit("10/minute")
def refresh(request: Request, body: RefreshRequest, session: Session = Depends(db)):
    token = session.scalar(
        select(RefreshToken)
        .where(
            RefreshToken.token_hash == hash_refresh(body.refreshToken),
            RefreshToken.revoked_at.is_(None),
            RefreshToken.expires_at > now_utc(),
        )
        .with_for_update()
    )
    if not token:
        raise HTTPException(status_code=401, detail="UNAUTHORIZED")
    user = session.get(User, token.user_id)
    if not user or user.disabled or user.suspended_at is not None:
        raise HTTPException(status_code=401, detail="UNAUTHORIZED")
    token.revoked_at = now_utc()
    token.last_used_at = now_utc()
    audit_event(session, request, event="refresh", user_id=user.id, email=user.email)
    response = create_session(session, user)
    session.commit()
    return response

@app.post("/v1/auth/logout", status_code=204)
@limiter.limit("30/minute")
def logout(request: Request, body: RefreshRequest, user: User = Depends(current_user), session: Session = Depends(db)):
    token = session.scalar(select(RefreshToken).where(RefreshToken.token_hash == hash_refresh(body.refreshToken), RefreshToken.user_id == user.id, RefreshToken.revoked_at.is_(None)))
    if token:
        token.revoked_at = now_utc()
    audit_event(session, request, event="logout", user_id=user.id, email=user.email)
    session.commit()
    return None

@app.get("/v1/auth/me", response_model=MeResponse)
def me(user: User = Depends(current_user)):
    return MeResponse(id=user.id, email=user.email, emailVerified=user.email_verified)

@app.get("/v1/audit/me", response_model=list[AuditResponse])
@limiter.limit("30/minute")
def my_audit(request: Request, user: User = Depends(current_user), session: Session = Depends(db)):
    rows = session.scalars(select(LoginAudit).where(LoginAudit.user_id == user.id).order_by(LoginAudit.occurred_at.desc()).limit(50)).all()
    return [AuditResponse(occurred_at=row.occurred_at, email=row.email, result=row.result, app_version=row.app_version, ip_hash=row.ip_hash) for row in rows]

def require_admin(user: User = Depends(current_user)) -> User:
    if user.email.lower() not in ADMIN_EMAILS:
        raise HTTPException(status_code=403, detail="ADMIN_ONLY")
    return user


@app.get("/v1/admin/login-audits", response_model=list[AuditResponse])
@limiter.limit("30/minute")
def login_audits(request: Request, user: User = Depends(require_admin), session: Session = Depends(db)):
    rows = session.scalars(select(LoginAudit).order_by(LoginAudit.occurred_at.desc()).limit(200)).all()
    return [AuditResponse(occurred_at=row.occurred_at, email=row.email, result=row.result, app_version=row.app_version, ip_hash=row.ip_hash) for row in rows]


@app.get("/v1/admin/users", response_model=list[AdminUserResponse])
@limiter.limit("30/minute")
def admin_users(request: Request, admin: User = Depends(require_admin), session: Session = Depends(db)):
    rows = session.scalars(select(User).order_by(User.created_at.desc()).limit(500)).all()
    return [AdminUserResponse(
        id=row.id, email=row.email, disabled=row.disabled, emailVerified=row.email_verified,
        createdAt=row.created_at, lastLoginAt=row.last_login_at, lastSeenAt=row.last_seen_at,
        suspendedAt=row.suspended_at, suspendedReason=row.suspended_reason,
    ) for row in rows]


@app.get("/v1/admin/sessions", response_model=list[AdminSessionResponse])
@limiter.limit("30/minute")
def admin_sessions(request: Request, admin: User = Depends(require_admin), session: Session = Depends(db)):
    rows = session.scalars(select(RefreshToken).order_by(RefreshToken.created_at.desc()).limit(500)).all()
    users = {row.id: row for row in session.scalars(select(User).where(User.id.in_([r.user_id for r in rows]))).all()}
    return [AdminSessionResponse(
        id=row.id, userId=row.user_id, email=users[row.user_id].email, createdAt=row.created_at,
        expiresAt=row.expires_at, lastUsedAt=row.last_used_at, revokedAt=row.revoked_at,
        active=row.revoked_at is None and (as_utc(row.expires_at) or now_utc()) > now_utc() and not users[row.user_id].disabled,
    ) for row in rows if row.user_id in users]


@app.post("/v1/admin/users/{user_id}/suspend", response_model=AdminUserResponse)
@limiter.limit("20/minute")
def suspend_user(request: Request, user_id: int, body: SuspendRequest, admin: User = Depends(require_admin), session: Session = Depends(db)):
    user = session.get(User, user_id)
    if not user:
        raise HTTPException(status_code=404, detail="USER_NOT_FOUND")
    if user.id == admin.id:
        raise HTTPException(status_code=400, detail="CANNOT_SUSPEND_SELF")
    user.disabled = True
    user.suspended_at = now_utc()
    user.suspended_reason = (body.reason or "Suspended by administrator").strip()
    session.query(RefreshToken).filter(RefreshToken.user_id == user.id, RefreshToken.revoked_at.is_(None)).update({RefreshToken.revoked_at: now_utc()})
    audit_event(session, request, event="admin_suspend", user_id=user.id, email=user.email)
    session.commit()
    return AdminUserResponse(id=user.id, email=user.email, disabled=user.disabled, emailVerified=user.email_verified, createdAt=user.created_at, lastLoginAt=user.last_login_at, lastSeenAt=user.last_seen_at, suspendedAt=user.suspended_at, suspendedReason=user.suspended_reason)


@app.post("/v1/admin/users/{user_id}/resume", response_model=AdminUserResponse)
@limiter.limit("20/minute")
def resume_user(request: Request, user_id: int, admin: User = Depends(require_admin), session: Session = Depends(db)):
    user = session.get(User, user_id)
    if not user:
        raise HTTPException(status_code=404, detail="USER_NOT_FOUND")
    user.disabled = False
    user.suspended_at = None
    user.suspended_reason = None
    audit_event(session, request, event="admin_resume", user_id=user.id, email=user.email)
    session.commit()
    return AdminUserResponse(id=user.id, email=user.email, disabled=user.disabled, emailVerified=user.email_verified, createdAt=user.created_at, lastLoginAt=user.last_login_at, lastSeenAt=user.last_seen_at, suspendedAt=user.suspended_at, suspendedReason=user.suspended_reason)


@app.post("/v1/admin/sessions/{session_id}/revoke", status_code=204)
@limiter.limit("30/minute")
def revoke_session(request: Request, session_id: int, admin: User = Depends(require_admin), session: Session = Depends(db)):
    token = session.get(RefreshToken, session_id)
    if not token:
        raise HTTPException(status_code=404, detail="SESSION_NOT_FOUND")
    token.revoked_at = now_utc()
    owner = session.get(User, token.user_id)
    if owner:
        audit_event(session, request, event="admin_revoke_session", user_id=owner.id, email=owner.email)
    session.commit()
    return None
