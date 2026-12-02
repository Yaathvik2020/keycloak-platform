#!/usr/bin/env python3
"""
Walk through the OAuth2 authorization code flow + PKCE by hand (stdlib only).

  python3 scripts/pkce_demo.py                 # normal login (acr silver)
  python3 scripts/pkce_demo.py --acr gold      # step-up: Keycloak asks for OTP
  python3 scripts/pkce_demo.py --tamper        # send a WRONG code_verifier -> Keycloak rejects it

Works against the local stack (make local-up && make local-tf): client "web-portal",
redirect http://localhost:3000/callback.
"""
import argparse
import base64
import hashlib
import http.server
import json
import secrets
import threading
import urllib.parse
import urllib.request
import webbrowser


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def decode_jwt_payload(jwt: str) -> dict:
    payload = jwt.split(".")[1]
    payload += "=" * (-len(payload) % 4)
    return json.loads(base64.urlsafe_b64decode(payload))


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--keycloak", default="http://localhost:8080")
    p.add_argument("--realm", default="rac")
    p.add_argument("--client-id", default="web-portal")
    p.add_argument("--port", type=int, default=3000)
    p.add_argument("--acr", default=None, help="request a level, e.g. gold (step-up)")
    p.add_argument("--tamper", action="store_true", help="send a wrong code_verifier")
    a = p.parse_args()

    redirect_uri = f"http://localhost:{a.port}/callback"
    base = f"{a.keycloak}/realms/{a.realm}/protocol/openid-connect"

    # 1. PKCE: random verifier, send only its SHA-256 hash (challenge)
    code_verifier = b64url(secrets.token_bytes(32))
    code_challenge = b64url(hashlib.sha256(code_verifier.encode()).digest())
    state = secrets.token_urlsafe(16)
    print(f"[1] code_verifier  (kept secret in the app): {code_verifier}")
    print(f"    code_challenge (sent to Keycloak)     : {code_challenge}")

    params = {
        "response_type": "code",
        "client_id": a.client_id,
        "redirect_uri": redirect_uri,
        "scope": "openid profile email",
        "state": state,
        "code_challenge": code_challenge,
        "code_challenge_method": "S256",
    }
    if a.acr:
        params["acr_values"] = a.acr
    auth_url = f"{base}/auth?{urllib.parse.urlencode(params)}"

    # 2. Tiny local server to receive the redirect with ?code=
    result = {}

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            q = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
            result.update({k: v[0] for k, v in q.items()})
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.end_headers()
            self.wfile.write(b"Login complete. Return to the terminal.")

        def log_message(self, *args):
            pass

    server = http.server.HTTPServer(("localhost", a.port), Handler)
    t = threading.Thread(target=server.handle_request)
    t.start()

    print(f"\n[2] Opening browser for login:\n    {auth_url}\n")
    webbrowser.open(auth_url)
    t.join()
    server.server_close()

    if "error" in result:
        raise SystemExit(f"Keycloak returned error: {result}")
    if result.get("state") != state:
        raise SystemExit("State mismatch: possible CSRF, aborting")
    print(f"[3] Got authorization code: {result['code'][:20]}...")

    # 3. Exchange code + verifier for tokens
    verifier = b64url(secrets.token_bytes(32)) if a.tamper else code_verifier
    body = urllib.parse.urlencode({
        "grant_type": "authorization_code",
        "client_id": a.client_id,
        "code": result["code"],
        "redirect_uri": redirect_uri,
        "code_verifier": verifier,
    }).encode()
    req = urllib.request.Request(f"{base}/token", data=body, method="POST")
    try:
        with urllib.request.urlopen(req) as resp:
            tokens = json.load(resp)
    except urllib.error.HTTPError as e:
        print(f"[4] Token request rejected ({e.code}): {e.read().decode()}")
        if a.tamper:
            print("    -> This is PKCE working: a stolen code is useless without the verifier.")
        return

    claims = decode_jwt_payload(tokens["access_token"])
    print("[4] Tokens received. Interesting access-token claims:")
    for k in ("iss", "aud", "azp", "acr", "exp", "scope", "preferred_username"):
        print(f"    {k:20} {claims.get(k)}")
    print(f"    expires_in           {tokens.get('expires_in')}s (access token)")
    print(f"    refresh_expires_in   {tokens.get('refresh_expires_in')}s (bounded by SSO idle)")


if __name__ == "__main__":
    main()
