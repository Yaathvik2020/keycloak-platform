# OAuth2 / OIDC guide for app teams

## Which flow do I use?

| App type | Flow | Client settings (module `client`) |
|---|---|---|
| SPA (React/Angular) | Authorization code + PKCE | `access_type = "PUBLIC"` |
| Mobile (iOS/Android) | Authorization code + PKCE via the **system browser** (AppAuth) | `PUBLIC`, claimed https link + private-use scheme |
| Server-side web app | Authorization code + PKCE + client secret | `CONFIDENTIAL` |
| Service to service | Client credentials | `CONFIDENTIAL`, `standard_flow_enabled = false`, `service_accounts_enabled = true` |
| API (resource server) | None. It only **validates** tokens | `standard_flow_enabled = false` |
| Anything using the password grant | **Not allowed for new clients** | see "ROPC" below |

## Authorization code flow + PKCE, step by step

1. The app creates a random `code_verifier` and computes `code_challenge = BASE64URL(SHA256(verifier))`.
2. The browser is redirected to
   `/realms/rac/protocol/openid-connect/auth?response_type=code&client_id=…&redirect_uri=…&state=…&code_challenge=…&code_challenge_method=S256`
3. The user logs in, running whatever the realm's browser flow requires (password, and OTP if level 2 is needed).
4. Keycloak redirects to `redirect_uri?code=…&state=…`. The redirect URI must **exactly** match a
   registered one. The app checks that `state` matches what it sent.
5. The app POSTs `code` + `code_verifier` to `/token`. Keycloak hashes the verifier and compares it
   to the stored challenge. If it doesn't match, the request is rejected.
6. The app receives the ID token, access token and refresh token.

**What PKCE protects against:** authorization code interception (another app on the phone
registered for the same scheme, codes leaking via logs, referrer headers or proxies). A stolen
code is useless without the verifier. Try it: `python3 scripts/pkce_demo.py --tamper`.

## ROPC (password grant) and why it's deprecated

`grant_type=password` sends the user's username and password **to the app**, which then
forwards them to Keycloak.

- The app (and its logs, crash reports and analytics SDKs) handles raw passwords.
- **No MFA, no step-up, no passkeys:** there is no browser step where Keycloak can ask for more.
- No SSO: every app gets a separate login.
- It trains users to type their corporate password into any screen, which helps phishing.
- OAuth 2.1 and the OAuth Security BCP (RFC 9700) remove or forbid it.

In this repo, ROPC is off by default. The `client` module refuses `allow_ropc = true` without a
`ropc_sunset_date`, and `verify-realm.sh` fails any ROPC client that has no sunset date.
The migration plan is in `runbooks/ropc-sunset.md`.

## Token and session lifetimes

| Setting | Value | Why |
|---|---|---|
| Access token | 5 min (admin-portal: 2 min) | Short exposure if leaked. Revocation is not instant |
| Refresh token | Rotated on every use (`revoke_refresh_token`) | A replayed old refresh token is rejected |
| SSO session idle | 30 min | No activity (and no refresh) for 30 min ends the session |
| SSO session max | 10 h | Forces a fresh login once per working day |
| Offline session idle | 30 days | Mobile "stay signed in" via `offline_access` |
| Step-up (gold) max age | 5 min | Sensitive actions need a recent OTP |

**Common bug:** "Session not active" on refresh. The SPA only refreshed when the user did
something, so after 30 idle minutes the SSO session had already expired. Fix it in the app:
handle `invalid_grant` by redirecting to login. Don't fix it by raising lifetimes.

## Step-up authentication

- The realm maps `acr` names to levels: `silver = 1`, `gold = 2`.
- An app asks for more with `acr_values=gold`. Keycloak checks the session's current level
  and prompts for OTP only if it's needed. Users without OTP are sent to enrol (CONFIGURE_TOTP).
- `admin-portal` sets `minimum.acr.value = gold`, so every login there needs MFA.
- **The API must enforce it:** check `acr == "gold"` in the access token before sensitive
  operations (for example `orders.write`). Keycloak issues the proof; the API decides what to allow.

## Validating tokens in an API

Check the signature against `/realms/rac/protocol/openid-connect/certs` (cache the JWKS and
refetch on an unknown `kid`). Then check `iss`, `exp`, that `aud` contains your client id
(for example `orders-api`), the required roles, and `acr` for step-up operations.
