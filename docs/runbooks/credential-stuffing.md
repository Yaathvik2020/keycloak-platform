# Runbook: mass lockouts / credential-stuffing attack

**Symptom:** spike in "account locked" tickets, many `LOGIN_ERROR` events with
`invalid_user_credentials` and `user_temporarily_disabled`.

## Confirm (SIEM, json-audit logs)
- Failures grouped by `ip` and by `detail.username`. **Many usernames from a few IPs or ASNs**
  means credential stuffing. **One username from many IPs** means a targeted attack.
- Is the success rate higher than normal? Successful logins from the attacking IPs mean
  **compromised accounts**. Force a password reset for those accounts immediately.

## Contain
1. WAF (in front of the ALB): block or rate-limit the offending IPs/ASNs, and add a rate-based rule
   on `POST /realms/*/login-actions/authenticate`.
2. Keep Keycloak's lockout **temporary** (it is: `permanent_lockout = false`). Permanent lockout
   would let the attacker lock out every real user.
3. Bulk-unlock real users after the attack:
   `DELETE /admin/realms/rac/attack-detection/brute-force/users` (clears all lockouts).

## Afterwards
- Tune `brute_force` in `terraform/keycloak-config/variables.tf` through a PR, if needed.
- Alert on the `LOGIN_ERROR` rate (for example more than 5x baseline for 5 minutes).
- Speed up the MFA rollout. Stolen passwords matter far less with OTP or passkeys.

## Note on multiple pods
Failure counters live in the distributed cache. If the pods don't form a cluster (for example
a NetworkPolicy blocks the cache ports), each pod counts separately and the effective threshold is
multiplied by the number of pods. Check that the cluster view in the startup logs lists all members.
