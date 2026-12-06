#!/usr/bin/env bash
# Post-apply guardrail: read the LIVE realm through the Admin API and fail if any
# security baseline is missing, whatever Terraform thinks it did.
#
# Env: KEYCLOAK_URL, KEYCLOAK_CLIENT_ID, and either KEYCLOAK_CLIENT_SECRET
#      (client_credentials) or KEYCLOAK_USER/KEYCLOAK_PASSWORD (local, admin-cli).
# Usage: scripts/verify-realm.sh <realm>
set -euo pipefail

REALM="${1:-rac}"
: "${KEYCLOAK_URL:?}" "${KEYCLOAK_CLIENT_ID:?}"
TOKEN_URL="${KEYCLOAK_URL}/realms/master/protocol/openid-connect/token"

if [[ -n "${KEYCLOAK_CLIENT_SECRET:-}" ]]; then
  TOKEN=$(curl -fsS "$TOKEN_URL" -d grant_type=client_credentials \
    -d client_id="$KEYCLOAK_CLIENT_ID" -d client_secret="$KEYCLOAK_CLIENT_SECRET" | jq -r .access_token)
else
  TOKEN=$(curl -fsS "$TOKEN_URL" -d grant_type=password \
    -d client_id="$KEYCLOAK_CLIENT_ID" -d username="${KEYCLOAK_USER:?}" -d password="${KEYCLOAK_PASSWORD:?}" | jq -r .access_token)
fi

api() { curl -fsS -H "Authorization: Bearer $TOKEN" "${KEYCLOAK_URL}/admin/realms/${REALM}$1"; }

REALM_JSON=$(api "")
EVENTS_JSON=$(api "/events/config")
CLIENTS_JSON=$(api "/clients?max=500")

fail=0
check() { # check "<description>" <jq-filter> <json>
  if echo "$3" | jq -e "$2" > /dev/null; then echo "  ✔ $1"; else echo "  ✘ $1"; fail=1; fi
}

echo "Realm '${REALM}' at ${KEYCLOAK_URL}"
echo "Realm policies:"
check "brute-force protection on"           '.bruteForceProtected == true'                     "$REALM_JSON"
check "temporary (not permanent) lockout"   '.permanentLockout == false'                       "$REALM_JSON"
check "password policy has length(12)"      '.passwordPolicy | contains("length(12)")'         "$REALM_JSON"
check "password history enforced"           '.passwordPolicy | contains("passwordHistory")'    "$REALM_JSON"
check "step-up browser flow bound"          '.browserFlow == "browser-step-up"'                "$REALM_JSON"
check "access token <= 5 min"               '.accessTokenLifespan <= 300'                      "$REALM_JSON"
check "refresh token rotation on"           '.revokeRefreshToken == true'                      "$REALM_JSON"
check "ssl required (external)"             '.sslRequired != "none"'                           "$REALM_JSON"

echo "Events:"
check "user events enabled"                 '.eventsEnabled == true'                           "$EVENTS_JSON"
check "admin events enabled"                '.adminEventsEnabled == true'                      "$EVENTS_JSON"
check "json-audit listener active"          '.eventsListeners | index("json-audit")'           "$EVENTS_JSON"

echo "Clients:"
check "no implicit flow anywhere"           '[.[] | select(.implicitFlowEnabled)] | length == 0' "$CLIENTS_JSON"
check "no wildcard redirect URIs (app clients)" \
  '[.[] | select((.clientId | test("^(account|account-console|admin-cli|broker|realm-management|security-admin-console)$")) | not) | .redirectUris[]? | select(contains("*"))] | length == 0' "$CLIENTS_JSON"
check "public redirect clients use PKCE S256" \
  '[.[] | select(.publicClient and .standardFlowEnabled and (.clientId | test("^(account|account-console|security-admin-console|admin-cli)$") | not)) | select(.attributes["pkce.code.challenge.method"] != "S256")] | length == 0' "$CLIENTS_JSON"
check "ROPC only on clients with a sunset date" \
  '[.[] | select(.directAccessGrantsEnabled and .clientId != "admin-cli") | select(.attributes["ropc.sunset.date"] == null)] | length == 0' "$CLIENTS_JSON"

if [[ $fail -ne 0 ]]; then
  echo "Security baseline FAILED for realm ${REALM}"; exit 1
fi
echo "Security baseline OK"
