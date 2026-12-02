# Runbook: "I can't log in"

Find the user's recent events (Admin console → Events, or the SIEM with `kind=user`):

| Event error | Meaning | Action |
|---|---|---|
| `invalid_user_credentials` | Wrong password or OTP | Password reset. If it's the OTP, check the phone clock is in sync |
| `user_temporarily_disabled` | Brute-force lockout | Wait, or unlock: Users → user → disable "temporarily locked" |
| `user_not_found` | Wrong realm, or a typo | Check which realm the app points to |
| `invalid_redirect_uri` | App misconfiguration | Fix the client's `valid_redirect_uris` in Terraform (exact match, trailing slash, http vs https) |
| `CODE_TO_TOKEN_ERROR` with `invalid_code_verifier` | App PKCE bug | App team: the verifier isn't stored or is regenerated between steps |
| `REFRESH_TOKEN_ERROR` with `invalid_token` / session not active | Session expired (idle 30m) | Expected. The app must redirect to login |
| Stuck in an "Update Password" loop | The new password fails policy | Check that the login theme shows policy errors. Tell the user the rules |
