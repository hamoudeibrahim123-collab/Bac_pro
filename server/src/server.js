import crypto from 'node:crypto';
import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import rateLimit from 'express-rate-limit';
import jwt from 'jsonwebtoken';
import argon2 from 'argon2';
import pg from 'pg';

const { Pool } = pg;
const app = express();
const port = Number(process.env.PORT || 8080);
const accessMinutes = Number(process.env.ACCESS_TOKEN_MINUTES || 15);
const refreshDays = Number(process.env.REFRESH_TOKEN_DAYS || 30);
const auditRetentionDays = Number(process.env.AUDIT_RETENTION_DAYS || 90);
const jwtSecret = process.env.JWT_SECRET;
const auditSecret = process.env.AUDIT_HASH_SECRET;
const databaseUrl = process.env.DATABASE_URL;

if (!jwtSecret || jwtSecret.length < 32) throw new Error('JWT_SECRET must be at least 32 characters.');
if (!auditSecret || auditSecret.length < 32) throw new Error('AUDIT_HASH_SECRET must be at least 32 characters.');
if (!databaseUrl) throw new Error('DATABASE_URL is required.');

const pool = new Pool({
  connectionString: databaseUrl,
  max: 10,
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 5000,
  ssl: process.env.DATABASE_SSL === 'false' ? false : { rejectUnauthorized: true },
});

app.disable('x-powered-by');
app.set('trust proxy', 1);
app.use(helmet({ contentSecurityPolicy: false, crossOriginEmbedderPolicy: false }));
app.use(cors({
  origin(origin, callback) {
    const allowed = (process.env.CORS_ORIGINS || '').split(',').map(v => v.trim()).filter(Boolean);
    if (!origin || allowed.includes(origin)) return callback(null, true);
    return callback(new Error('Origin not allowed'));
  },
  methods: ['GET', 'POST'],
  allowedHeaders: ['Content-Type', 'Authorization'],
}));
app.use(express.json({ limit: process.env.MAX_BODY_BYTES || '256kb' }));

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 10,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  message: { error: 'TOO_MANY_ATTEMPTS' },
});
const apiLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 300,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
});

const normalizeEmail = value => String(value || '').trim().toLowerCase();
const validEmail = email => /^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$/.test(email);
const hashAuditValue = value => crypto.createHmac('sha256', auditSecret).update(value || '').digest('hex');
const hashRefresh = token => crypto.createHash('sha256').update(token).digest('hex');
const newRefreshToken = () => crypto.randomBytes(48).toString('base64url');

async function audit(req, event, userId = null, email = null) {
  const ip = req.ip || req.socket.remoteAddress || '';
  const userAgent = String(req.get('user-agent') || '').slice(0, 512);
  await pool.query(
    'INSERT INTO login_audit(user_id,email_snapshot,event,ip_hash,user_agent) VALUES($1,$2,$3,$4,$5)',
    [userId, email, event, hashAuditValue(ip), userAgent],
  );
}

function signAccess(user) {
  return jwt.sign({ sub: user.id, email: user.email }, jwtSecret, {
    expiresIn: accessMinutes * 60,
    issuer: 'bac-pro-api',
    audience: 'bac-pro-app',
  });
}

async function issueSession(req, user) {
  const refresh = newRefreshToken();
  await pool.query(
    'INSERT INTO refresh_tokens(user_id,token_hash,expires_at) VALUES($1,$2,NOW()+($3 || \' days\')::interval)',
    [user.id, hashRefresh(refresh), refreshDays],
  );
  return {
    accessToken: signAccess(user),
    refreshToken: refresh,
    expiresIn: accessMinutes * 60,
    user: { id: user.id, email: user.email, emailVerified: user.email_verified },
  };
}

async function requireAuth(req, res, next) {
  try {
    const header = req.get('authorization') || '';
    if (!header.startsWith('Bearer ')) return res.status(401).json({ error: 'UNAUTHORIZED' });
    const payload = jwt.verify(header.slice(7), jwtSecret, {
      issuer: 'bac-pro-api',
      audience: 'bac-pro-app',
    });
    const result = await pool.query(
      'SELECT id,email,email_verified,disabled FROM users WHERE id=$1',
      [payload.sub],
    );
    const user = result.rows[0];
    if (!user || user.disabled) return res.status(401).json({ error: 'UNAUTHORIZED' });
    req.user = user;
    next();
  } catch {
    return res.status(401).json({ error: 'UNAUTHORIZED' });
  }
}

app.get('/health', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ ok: true, service: 'bac-pro-api' });
  } catch {
    res.status(503).json({ ok: false });
  }
});

app.post('/v1/auth/register', authLimiter, async (req, res, next) => {
  try {
    const email = normalizeEmail(req.body?.email);
    const password = String(req.body?.password || '');
    if (!validEmail(email) || password.length < 8 || password.length > 128) {
      return res.status(400).json({ error: 'INVALID_CREDENTIALS' });
    }
    const passwordHash = await argon2.hash(password, {
      type: argon2.argon2id,
      memoryCost: 65536,
      timeCost: 3,
      parallelism: 1,
    });
    const inserted = await pool.query(
      'INSERT INTO users(email,password_hash) VALUES($1,$2) RETURNING id,email,email_verified',
      [email, passwordHash],
    );
    const user = inserted.rows[0];
    await audit(req, 'register', user.id, user.email);
    res.status(201).json(await issueSession(req, user));
  } catch (error) {
    if (error?.code === '23505') return res.status(409).json({ error: 'EMAIL_EXISTS' });
    next(error);
  }
});

app.post('/v1/auth/login', authLimiter, async (req, res, next) => {
  try {
    const email = normalizeEmail(req.body?.email);
    const password = String(req.body?.password || '');
    const result = await pool.query(
      'SELECT id,email,password_hash,email_verified,disabled FROM users WHERE email=$1',
      [email],
    );
    const user = result.rows[0];
    const ok = Boolean(
      user &&
      !user.disabled &&
      await argon2.verify(user.password_hash, password).catch(() => false),
    );
    if (!ok) {
      await audit(req, 'login_failure', user?.id || null, email || null);
      return res.status(401).json({ error: 'INVALID_LOGIN' });
    }
    await audit(req, 'login_success', user.id, user.email);
    return res.json(await issueSession(req, user));
  } catch (error) {
    next(error);
  }
});

app.post('/v1/auth/refresh', authLimiter, async (req, res, next) => {
  try {
    const raw = String(req.body?.refreshToken || '');
    if (raw.length < 32) return res.status(401).json({ error: 'UNAUTHORIZED' });
    const result = await pool.query(
      'SELECT u.id,u.email,u.email_verified,u.disabled,r.id AS token_id FROM refresh_tokens r JOIN users u ON u.id=r.user_id WHERE r.token_hash=$1 AND r.revoked_at IS NULL AND r.expires_at>NOW()',
      [hashRefresh(raw)],
    );
    const row = result.rows[0];
    if (!row || row.disabled) return res.status(401).json({ error: 'UNAUTHORIZED' });
    await pool.query(
      'UPDATE refresh_tokens SET revoked_at=NOW(),last_used_at=NOW() WHERE id=$1',
      [row.token_id],
    );
    const session = await issueSession(req, row);
    await audit(req, 'refresh', row.id, row.email);
    res.json(session);
  } catch (error) {
    next(error);
  }
});

app.post('/v1/auth/logout', apiLimiter, requireAuth, async (req, res, next) => {
  try {
    const raw = String(req.body?.refreshToken || '');
    if (raw) {
      await pool.query(
        'UPDATE refresh_tokens SET revoked_at=NOW() WHERE token_hash=$1 AND user_id=$2',
        [hashRefresh(raw), req.user.id],
      );
    }
    await audit(req, 'logout', req.user.id, req.user.email);
    res.status(204).send();
  } catch (error) {
    next(error);
  }
});

app.get('/v1/auth/me', apiLimiter, requireAuth, (req, res) => {
  res.json({
    id: req.user.id,
    email: req.user.email,
    emailVerified: req.user.email_verified,
  });
});

app.get('/v1/audit/me', apiLimiter, requireAuth, async (req, res, next) => {
  try {
    const result = await pool.query(
      'SELECT event,created_at,user_agent FROM login_audit WHERE user_id=$1 ORDER BY created_at DESC LIMIT 50',
      [req.user.id],
    );
    res.json({ events: result.rows });
  } catch (error) {
    next(error);
  }
});

setInterval(async () => {
  try {
    await pool.query(
      'DELETE FROM refresh_tokens WHERE expires_at < NOW() OR revoked_at < NOW() - INTERVAL \'30 days\'',
    );
    await pool.query(
      'DELETE FROM login_audit WHERE created_at < NOW() - ($1 || \' days\')::interval',
      [auditRetentionDays],
    );
  } catch (error) {
    console.error('maintenance failed', error);
  }
}, 60 * 60 * 1000).unref();

app.use((error, _req, res, _next) => {
  console.error('request failed', error);
  if (res.headersSent) return;
  res.status(500).json({ error: 'SERVER_ERROR' });
});

app.listen(port, '0.0.0.0', () => {
  console.log('Bac Pro API listening on port ' + port);
});
