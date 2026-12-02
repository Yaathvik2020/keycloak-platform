#!/usr/bin/env bash
# Shows the DEPRECATED password grant (ROPC) against the legacy client, and why it's bad:
#  - the app sees the user's raw password
#  - no MFA / step-up is possible (no browser, no OTP form), so acr is never "gold"
#  - every other client (PKCE ones) rejects it
#
# Usage (local stack): scripts/ropc_demo.sh test.user '<password>'
set -euo pipefail

KC="${KEYCLOAK_URL:-http://localhost:8080}"
TOKEN_URL="$KC/realms/rac/protocol/openid-connect/token"
USERNAME="${1:?username}"
PASSWORD="${2:?password}"

echo "== legacy-mobile-ropc (ROPC allowed until its sunset date) =="
curl -sS "$TOKEN_URL" -d grant_type=password -d client_id=legacy-mobile-ropc \
  -d username="$USERNAME" -d password="$PASSWORD" \
  | jq '{error, error_description, expires_in, got_access_token: (.access_token != null)}'
echo "   ^ the app had to handle the raw password, and no OTP was asked: ROPC cannot do MFA."

echo
echo "== web-portal (ROPC disabled, must use auth code + PKCE) =="
curl -sS "$TOKEN_URL" -d grant_type=password -d client_id=web-portal \
  -d username="$USERNAME" -d password="$PASSWORD" | jq .
