// Minimal OIDC app ("relying party") for our Keycloak realm.
//
// What it shows:
//   /login            -> redirect to Keycloak (authorization code flow + PKCE)
//   /callback         -> exchange the code for tokens, read the ID token
//   /login?acr=gold   -> step-up: ask Keycloak for password + OTP
//   /api/profile      -> an API that accepts any valid access token
//   /api/pay          -> an API that requires acr=gold (RFC 9470 step-up challenge)
//   /logout           -> RP-initiated logout at Keycloak
//
// Run:  OIDC_ISSUER=https://auth-dev.ksysglobaltech.online/realms/rac npm start

import crypto from 'node:crypto';
import express from 'express';
import session from 'express-session';
import * as client from 'openid-client';
import { createRemoteJWKSet, jwtVerify } from 'jose';

// ---------------------------------------------------------------------------
// 1. Configuration: the ONLY two things an app needs from the Keycloak team
// ---------------------------------------------------------------------------
const ISSUER = process.env.OIDC_ISSUER ?? 'https://auth-dev.ksysglobaltech.online/realms/rac';
const CLIENT_ID = process.env.OIDC_CLIENT_ID ?? 'oidc-demo';
const APP_URL = process.env.APP_URL ?? 'http://localhost:3000';
const REDIRECT_URI = `${APP_URL}/callback`;
const PORT = Number(new URL(APP_URL).port || 3000);

// Discovery: reads ISSUER/.well-known/openid-configuration and learns every endpoint.
// Public client (SPA-like, no secret) -> client.None(); PKCE protects the code instead.
const config = await client.discovery(
  new URL(ISSUER),
  CLIENT_ID,
  undefined,
  client.None(),
  ISSUER.startsWith('http://') ? { execute: [client.allowInsecureRequests] } : undefined, // local http stack only
);
const meta = config.serverMetadata();
console.log(`Discovered issuer ${meta.issuer}`);
console.log(`  authorization_endpoint ${meta.authorization_endpoint}`);
console.log(`  token_endpoint         ${meta.token_endpoint}`);

// The API side checks token signatures with Keycloak's public keys (JWKS).
const JWKS = createRemoteJWKSet(new URL(meta.jwks_uri));

// ---------------------------------------------------------------------------
// 2. Web app (the "relying party")
// ---------------------------------------------------------------------------
const app = express();
app.use(session({
  secret: crypto.randomBytes(32).toString('hex'),
  resave: false,
  saveUninitialized: false,
  cookie: { httpOnly: true, sameSite: 'lax' },
}));

const decode = (jwt) => JSON.parse(Buffer.from(jwt.split('.')[1], 'base64url').toString());
const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const page = (body) => `<!doctype html><meta charset="utf-8"><title>OIDC demo</title>
<style>body{font-family:system-ui,sans-serif;max-width:760px;margin:40px auto;padding:0 16px;line-height:1.5}
table{border-collapse:collapse}td{border:1px solid #ccc;padding:4px 10px}a.btn{display:inline-block;margin:4px 8px 4px 0;
padding:6px 12px;border:1px solid #555;border-radius:6px;text-decoration:none;color:inherit}pre{background:#f4f4f4;padding:10px;overflow:auto}</style>
<h1>OIDC demo app</h1><p>Issuer: <code>${esc(ISSUER)}</code> · Client: <code>${esc(CLIENT_ID)}</code></p>${body}`;

app.get('/', (req, res) => {
  const t = req.session.tokens;
  if (!t) {
    return res.send(page(`<p>You are not logged in.</p>
      <a class="btn" href="/login">Log in (silver: password)</a>
      <a class="btn" href="/login?acr=gold">Log in (gold: password + OTP)</a>`));
  }
  const id = decode(t.id_token);
  const at = decode(t.access_token);
  const rows = ['preferred_username', 'name', 'email', 'sub', 'acr', 'auth_time', 'iss', 'aud', 'exp']
    .map((k) => `<tr><td>${k}</td><td>${esc(Array.isArray(id[k]) ? id[k].join(', ') : id[k])}</td></tr>`).join('');
  res.send(page(`<p>Welcome, <b>${esc(id.name ?? id.preferred_username)}</b>. Login level (acr): <b>${esc(id.acr)}</b></p>
    <h2>ID token (who you are)</h2><table>${rows}</table>
    <h2>Access token (what you may call)</h2>
    <p>azp <code>${esc(at.azp)}</code> · scope <code>${esc(at.scope)}</code> · expires in
    <code>${Math.max(0, at.exp - Math.floor(Date.now() / 1000))}s</code></p>
    <h2>Call the API</h2>
    <a class="btn" href="/call/profile">GET /api/profile (any login)</a>
    <a class="btn" href="/call/pay">POST /api/pay (needs gold)</a>
    <a class="btn" href="/login?acr=gold">Step up to gold</a>
    <a class="btn" href="/logout">Log out</a>`));
});

// Step 1 of the flow: send the browser to Keycloak
app.get('/login', async (req, res) => {
  const codeVerifier = client.randomPKCECodeVerifier();               // kept secret in the session
  const codeChallenge = await client.calculatePKCECodeChallenge(codeVerifier); // sent to Keycloak
  const state = client.randomState();
  const nonce = client.randomNonce();
  req.session.oidc = { codeVerifier, state, nonce };

  const params = {
    redirect_uri: REDIRECT_URI,
    scope: 'openid profile email',
    code_challenge: codeChallenge,
    code_challenge_method: 'S256',
    state,
    nonce,
  };
  if (req.query.acr) params.acr_values = String(req.query.acr);       // step-up: silver | gold

  const url = client.buildAuthorizationUrl(config, params);
  console.log(`-> redirecting to Keycloak: ${url.href}`);
  res.redirect(url.href);
});

// Step 2: Keycloak sends the browser back with ?code=...; exchange it for tokens
app.get('/callback', async (req, res, next) => {
  try {
    const o = req.session.oidc;
    if (!o) return res.redirect('/');
    const tokens = await client.authorizationCodeGrant(
      config,
      new URL(req.originalUrl, APP_URL),
      { pkceCodeVerifier: o.codeVerifier, expectedState: o.state, expectedNonce: o.nonce },
    );
    // the library has already verified the ID token (issuer, audience, signature, nonce, expiry)
    req.session.tokens = { id_token: tokens.id_token, access_token: tokens.access_token };
    delete req.session.oidc;
    console.log(`<- logged in as ${tokens.claims().preferred_username} (acr=${tokens.claims().acr})`);
    res.redirect('/');
  } catch (e) {
    next(e);
  }
});

// Step 3: logout at Keycloak too (ends the SSO session), then come back here
app.get('/logout', (req, res) => {
  const idToken = req.session.tokens?.id_token;
  req.session.destroy(() => {
    if (!idToken) return res.redirect('/');
    const url = client.buildEndSessionUrl(config, {
      id_token_hint: idToken,
      post_logout_redirect_uri: `${APP_URL}/`,
    });
    res.redirect(url.href);
  });
});

// ---------------------------------------------------------------------------
// 3. The API (resource server): trusts ONLY a valid Keycloak access token
// ---------------------------------------------------------------------------
async function requireToken(req, res, next) {
  const auth = req.get('authorization') ?? '';
  if (!auth.startsWith('Bearer ')) return res.status(401).set('WWW-Authenticate', 'Bearer').json({ error: 'missing token' });
  try {
    const { payload } = await jwtVerify(auth.slice(7), JWKS, { issuer: ISSUER }); // signature + iss + exp
    if (payload.azp !== CLIENT_ID) throw new Error(`token was issued to ${payload.azp}`); // (real APIs check aud)
    req.user = payload;
    next();
  } catch (e) {
    res.status(401).set('WWW-Authenticate', 'Bearer error="invalid_token"').json({ error: e.message });
  }
}

// Step-up: RFC 9470 "insufficient_user_authentication" challenge when acr is too low
const requireAcr = (level) => (req, res, next) => {
  if (req.user.acr === level) return next();
  res.status(401)
    .set('WWW-Authenticate', `Bearer error="insufficient_user_authentication", acr_values="${level}", max_age="300"`)
    .json({ error: `this action needs acr=${level}, your token has acr=${req.user.acr}` });
};

app.get('/api/profile', requireToken, (req, res) =>
  res.json({ user: req.user.preferred_username, acr: req.user.acr, roles: req.user.realm_access?.roles ?? [] }));

app.post('/api/pay', requireToken, requireAcr('gold'), (req, res) =>
  res.json({ ok: true, message: `payment approved for ${req.user.preferred_username}` }));

// The web app calling its own API with the user's access token (backend-for-frontend style)
app.get('/call/:name', async (req, res) => {
  const t = req.session.tokens;
  if (!t) return res.redirect('/');
  const method = req.params.name === 'pay' ? 'POST' : 'GET';
  const r = await fetch(`${APP_URL}/api/${req.params.name}`, { method, headers: { authorization: `Bearer ${t.access_token}` } });
  const body = await r.text();
  const challenge = r.headers.get('www-authenticate') ?? '';
  const stepUp = challenge.includes('insufficient_user_authentication')
    ? '<p><b>The API asked for a stronger login.</b> <a class="btn" href="/login?acr=gold">Step up to gold</a></p>' : '';
  res.send(page(`<h2>${method} /api/${esc(req.params.name)} → HTTP ${r.status}</h2>
    ${challenge ? `<p>WWW-Authenticate: <code>${esc(challenge)}</code></p>` : ''}<pre>${esc(body)}</pre>${stepUp}
    <a class="btn" href="/">Back</a>`));
});

app.use((err, req, res, _next) => {
  console.error(err);
  res.status(500).send(page(`<h2>Error</h2><pre>${esc(err.message)}</pre><a class="btn" href="/">Back</a>`));
});

app.listen(PORT, () => console.log(`OIDC demo on ${APP_URL}`));
