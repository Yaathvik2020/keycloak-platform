# Runbook: retire the ROPC (password grant) client

Client: `legacy-mobile-ropc`. Sunset: **2027-03-31**.

1. **Measure:** in the SIEM, count `LOGIN` events with `clientId=legacy-mobile-ropc` and
   `detail.grant_type=password` per day, and by app version if the app sends it.
2. **Replace:** the mobile team ships AppAuth (auth code + PKCE, system browser) with client
   `mobile-app`. Users now get SSO, MFA and passkeys.
3. **Nudge:** in-app message on old versions, then a forced update (minimum supported version)
   about 4 weeks before the sunset date.
4. **Turn off:** when daily ROPC logins are close to zero, set `enable_legacy_ropc_client = false` in
   `env/<env>.tfvars` (dev → stage → prod). The plan shows the client being **destroyed**. That's expected.
5. **Confirm:** `scripts/verify-realm.sh` reports no ROPC clients.
