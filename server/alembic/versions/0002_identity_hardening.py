"""Harden identity indexes and row-level security."""
from alembic import op

revision = "0002_identity_hardening"
down_revision = "0001_identity_baseline"
branch_labels = None
depends_on = None

def upgrade() -> None:
    op.execute("ALTER TABLE users ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE refresh_tokens ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE login_audits ENABLE ROW LEVEL SECURITY")
    op.execute("CREATE INDEX IF NOT EXISTS ix_refresh_tokens_active_user ON refresh_tokens(user_id, expires_at) WHERE revoked_at IS NULL")
    op.execute("CREATE INDEX IF NOT EXISTS ix_login_audits_user_time ON login_audits(user_id, occurred_at DESC)")

def downgrade() -> None:
    op.execute("DROP INDEX IF EXISTS ix_login_audits_user_time")
    op.execute("DROP INDEX IF EXISTS ix_refresh_tokens_active_user")
    op.execute("ALTER TABLE login_audits DISABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE refresh_tokens DISABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE users DISABLE ROW LEVEL SECURITY")
