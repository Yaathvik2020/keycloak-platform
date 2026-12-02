# Talking about this project in an interview

Use the project to explain **decisions**, not files. One sentence on what, then why.

| Topic | What to say |
|---|---|
| Realms | One realm per user population (`rac`), master realm only for admins and the Terraform service client |
| Flows / MFA / step-up | Copied browser flow with Level-of-Authentication conditions: silver = password, gold = password + OTP; admin portal forces gold via `minimum.acr.value`; APIs must check `acr` |
| Required actions | CONFIGURE_TOTP used to roll out MFA in waves; UPDATE_PASSWORD / VERIFY_EMAIL for onboarding |
| Password policy | One policy string in a module, so it's identical everywhere; hashing changes are a capacity question (load test) |
| Brute force | Temporary lockout only, because permanent lockout is a DoS weapon in credential stuffing; WAF does rate limiting |
| Events | 7 days in the DB, long-term via a custom `json-audit` SPI listener to the SIEM, with sensitive details redacted |
| PKCE / redirect clients | The client module makes S256 the default and rejects wildcards and plain PKCE at plan time (preconditions); verify script double-checks the live realm |
| ROPC | Why it's deprecated (no MFA, the app sees passwords, OAuth 2.1), plus a measured sunset with a mandatory date on the client |
| Terraform | Two stacks, separate state; PR plans for all envs; apply the saved plan; nightly drift detection; provider quirks with flows |
| Image | Multi-stage: Gradle compiles the SPI + pulls the AWS JDBC wrapper → `kc.sh build` → slim runtime with `--optimized` |
| K8s | Keycloak Operator CR, update strategy Auto (rolling for patches), vendored CRDs applied server-side before helmfile, PDB, zone spread |
| AWS | Aurora Multi-AZ with the AWS JDBC wrapper and a short DNS TTL; SSM → External Secrets via IRSA; ECR with immutable tags; GitHub OIDC, no static keys |
| CI/CD | Tag `v<keycloak>-r<n>` must match the Dockerfile; Trivy gate; same tag promoted dev → stage → prod with environment approvals |

Practise each story as: **situation → what I checked → fix → what I changed so it can't happen again**.
Only claim what you have actually done or practised here.
