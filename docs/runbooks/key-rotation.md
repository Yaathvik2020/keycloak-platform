# Runbook: rotate realm signing keys (RS256)

Goal: no app sees an invalid signature at any point.

1. **Add** a new `rsa-generated` key provider in realm `rac` with a **higher priority** than the
   current one. New tokens are signed with it, and both keys are published in JWKS.
2. **Wait** longer than the longest-lived token or session (SSO max is 10h; wait at least 24h). Offline
   tokens are long-lived but validated by Keycloak itself.
3. Set the old key to **passive**: it is no longer used for signing but still verifies. Wait another day.
4. **Disable**, then delete the old key.

Before starting, check that every resource server refetches JWKS on an unknown `kid`. An API that
cached JWKS forever once failed after step 1.
