# OIDC demo app

A ~200-line Node.js app that logs in to our Keycloak with **OpenID Connect**
(authorization code + PKCE), shows the **ID token**, does **step-up** to `gold`,
and has an **API that checks the access token** (with an RFC 9470 step-up challenge).

## What it needs from Keycloak

| Setting | Value |
|---|---|
| Issuer | `https://auth-dev.ksysglobaltech.online/realms/rac` (or `http://localhost:8080/realms/rac` locally) |
| Client ID | `oidc-demo` (created by Terraform: `enable_oidc_demo_client = true`) |
| Redirect URI | `http://localhost:3000/callback` |

## Run

```bash
cd apps/oidc-demo
npm install
OIDC_ISSUER=https://auth-dev.ksysglobaltech.online/realms/rac npm start
# open http://localhost:3000
```

## Try

1. **Log in (silver)** → password only → the page shows your ID token claims, `acr = silver`
2. **GET /api/profile** → `200`
3. **POST /api/pay** → `401` with `WWW-Authenticate: … insufficient_user_authentication, acr_values="gold"`
4. **Step up to gold** → Keycloak asks only for the OTP → `acr = gold`
5. **POST /api/pay** → `200 payment approved`
6. **Log out** → ends the Keycloak session too

## Where each OIDC step is in `server.js`

| Step | Code |
|---|---|
| Discovery (find endpoints from the issuer) | `client.discovery(...)` |
| Redirect to Keycloak with PKCE | `/login`: `randomPKCECodeVerifier`, `calculatePKCECodeChallenge`, `buildAuthorizationUrl` |
| Step-up | `/login?acr=gold` → `acr_values` |
| Code → tokens (+ ID token validation) | `/callback`: `authorizationCodeGrant` |
| API token check | `requireToken`: `jwtVerify` against Keycloak's JWKS |
| Step-up enforcement in the API | `requireAcr('gold')` |
| Logout | `/logout`: `buildEndSessionUrl` |
