from datetime import datetime, timedelta, timezone
import os
import hashlib
import hmac

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError, VerificationError
from fastapi import Depends, FastAPI, HTTPException, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy import DateTime, Integer, String, create_engine, select
from sqlalchemy.orm import DeclarativeBase, Mapped, Session, mapped_column, sessionmaker
from slowapi import Limiter, _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from slowapi.util import get_remote_address

DATABASE_URL = os.environ["DATABASE_URL"]
JWT_SECRET = os.environ["JWT_SECRET"]
JWT_EXPIRE_MINUTES = int(os.getenv("JWT_EXPIRE_MINUTES", "60"))
AUDIT_IP_SECRET = os.getenv("AUDIT_IP_SECRET", JWT_SECRET)
ADMIN_EMAILS = {x.strip().lower() for x in os.getenv("ADMIN_EMAILS", "").split(",") if x.strip()}
if len(JWT_SECRET) < 32:
    raise RuntimeError("JWT_SECRET must be at least 32 characters")

engine = create_engine(DATABASE_URL, pool_pre_ping=True)
SessionLocal = sessionmaker(bind=engine, expire_on_commit=False)
ph = PasswordHasher()
bearer = HTTPBearer(auto_error=False)
limiter = Limiter(key_func=get_remote_address, default_limits=["120/minute"])
app = FastAPI(title="Bac Pro API", version="1.0.0")
app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

class Base(DeclarativeBase):
    pass

class User(Base):
    __tablename__ = "users"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    email: Mapped[str] = mapped_column(String(320), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(512))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc))
    last_login_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

class LoginAudit(Base):
    __tablename__ = "login_audits"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(Integer, index=True)
    email: Mapped[str] = mapped_column(String(320))
    occurred_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc))
    ip_hash: Mapped[str | None] = mapped_column(String(128), nullable=True)
    user_agent: Mapped[str | None] = mapped_column(String(512), nullable=True)
    app_version: Mapped[str | None] = mapped_column(String(64), nullable=True)
    result: Mapped[str] = mapped_column(String(32))

class RegisterRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=10, max_length=128)

class LoginRequest(RegisterRequest):
    app_version: str | None = Field(default=None, max_length=64)

class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_in: int

class MeResponse(BaseModel):
    id: int
    email: EmailStr
    created_at: datetime
    last_login_at: datetime | None

def db():
    with SessionLocal() as session:
        yield session

def audit_ip(request: Request) -> str | None:
    ip = request.client.host if request.client else None
    if not ip:
        return None
    return hmac.new(AUDIT_IP_SECRET.encode(), ip.encode(), hashlib.sha256).hexdigest()

def issue_token(user: User) -> str:
    now = datetime.now(timezone.utc)
    payload = {"sub": str(user.id), "iat": now, "exp": now + timedelta(minutes=JWT_EXPIRE_MINUTES)}
    return jwt.encode(payload, JWT_SECRET, algorithm="HS256")

def current_user(credentials: HTTPAuthorizationCredentials | None = Depends(bearer), session: Session = Depends(db)) -> User:
    if not credentials:
        raise HTTPException(status_code=401, detail="Authentication required")
    try:
        payload = jwt.decode(credentials.credentials, JWT_SECRET, algorithms=["HS256"])
        user_id = int(payload["sub"])
    except (jwt.PyJWTError, KeyError, ValueError):
        raise HTTPException(status_code=401, detail="Invalid or expired token")
    user = session.get(User, user_id)
    if not user:
        raise HTTPException(status_code=401, detail="Account not found")
    return user

@app.on_event("startup")
def startup():
    Base.metadata.create_all(engine)

@app.get("/health")
def health():
    return {"status": "ok"}

@app.post("/auth/register", response_model=TokenResponse, status_code=201)
@limiter.limit("5/minute")
def register(request: Request, body: RegisterRequest, session: Session = Depends(db)):
    email = body.email.lower()
    if session.scalar(select(User).where(User.email == email)):
        raise HTTPException(status_code=409, detail="Email already registered")
    user = User(email=email, password_hash=ph.hash(body.password))
    session.add(user)
    session.commit()
    session.refresh(user)
    session.add(LoginAudit(user_id=user.id, email=user.email, result="register", user_agent=request.headers.get("user-agent"), ip_hash=audit_ip(request)))
    session.commit()
    return TokenResponse(access_token=issue_token(user), expires_in=JWT_EXPIRE_MINUTES * 60)

@app.post("/auth/login", response_model=TokenResponse)
@limiter.limit("8/minute")
def login(request: Request, body: LoginRequest, session: Session = Depends(db)):
    email = body.email.lower()
    user = session.scalar(select(User).where(User.email == email))
    ok = False
    if user:
        try:
            ok = ph.verify(user.password_hash, body.password)
        except (VerifyMismatchError, VerificationError):
            ok = False
    if not ok:
        session.add(LoginAudit(user_id=user.id if user else 0, email=email, result="failure", user_agent=request.headers.get("user-agent"), app_version=body.app_version, ip_hash=audit_ip(request)))
        session.commit()
        raise HTTPException(status_code=401, detail="Invalid email or password")
    if ph.check_needs_rehash(user.password_hash):
        user.password_hash = ph.hash(body.password)
    user.last_login_at = datetime.now(timezone.utc)
    session.add(LoginAudit(user_id=user.id, email=user.email, result="success", user_agent=request.headers.get("user-agent"), app_version=body.app_version, ip_hash=audit_ip(request)))
    session.commit()
    return TokenResponse(access_token=issue_token(user), expires_in=JWT_EXPIRE_MINUTES * 60)

@app.get("/auth/me", response_model=MeResponse)
def me(user: User = Depends(current_user)):
    return MeResponse(id=user.id, email=user.email, created_at=user.created_at, last_login_at=user.last_login_at)


class AuditResponse(BaseModel):
    occurred_at: datetime
    email: EmailStr
    result: str
    app_version: str | None
    ip_hash: str | None

@app.get("/admin/login-audits", response_model=list[AuditResponse])
@limiter.limit("30/minute")
def login_audits(request: Request, user: User = Depends(current_user), session: Session = Depends(db)):
    if user.email not in ADMIN_EMAILS:
        raise HTTPException(status_code=403, detail="Admin access required")
    rows = session.scalars(select(LoginAudit).order_by(LoginAudit.occurred_at.desc()).limit(200)).all()
    return [AuditResponse(occurred_at=x.occurred_at, email=x.email, result=x.result, app_version=x.app_version, ip_hash=x.ip_hash) for x in rows]
