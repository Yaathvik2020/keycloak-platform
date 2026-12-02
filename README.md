# keycloak-platform

Production-style Keycloak identity platform on AWS. Everything is code:
image, AWS infrastructure, Keycloak configuration, Kubernetes deployment and CI/CD.

| Layer | Tech | Folder |
|---|---|---|
| Keycloak config (realms, flows, required actions, password policy, brute force, events, clients) | Terraform + `keycloak/keycloak` provider | `terraform/keycloak-config` |
| AWS infra (Aurora, ECR, SSM, IRSA, GitHub OIDC roles) | Terraform + AWS provider | `terraform/aws-infra` |
| Container image (extensions, theme, optimized build) | Dockerfile (multi-stage) + Gradle | `image/` |
| Runtime on EKS | Keycloak Operator + CRDs, Helm charts, helmfile | `deploy/` |
| CI/CD | GitHub Actions, tag-based releases | `.github/workflows` |
| Runbooks & guides | Markdown | `docs/` |

Keycloak **26.8.2**, Keycloak Terraform provider **~> 5.7**, Terraform **>= 1.10**.

---

## Architecture

```
                 ┌────────────── GitHub ───────────────┐
                 │ PR: ci.yml (gradle, docker, tf      │
                 │     validate, helm render, trivy)   │
   git tag ─────►│ release-image.yml ── build+scan ────┼──► ECR  keycloak:v26.8.2-r1 (immutable)
   v26.8.2-r1    │ terraform.yml  plan → approve → apply ──► Keycloak Admin API (realm "rac")
                 │ deploy.yml     helmfile diff/apply ─┼──► EKS
                 └─────────────────────────────────────┘
                         (AWS access via GitHub OIDC, no static keys)

  Users / apps ──HTTPS──► ALB (ACM cert, WAF rate limits)
                              │
                     ┌────────▼────────── EKS, namespace "iam" ─────────────┐
                     │ Keycloak Operator ──manages──► Keycloak pods x3       │
                     │                                (1 per AZ, PDB)        │
                     │ External Secrets ──SSM──► Secret keycloak-db ─┐       │
                     └───────────────────────────────────────────────┼──────┘
                                                                     ▼
                                    Aurora PostgreSQL (Multi-AZ, AWS JDBC wrapper)
```

### Realm "rac" at a glance

| Setting | Value | Where |
|---|---|---|
| Password policy | length 12, upper/lower/digit/special, not username/email, history 5 | `modules/realm` |
| Brute force | 5 failures, +60s per failure, max 15 min, **temporary** lockout | `modules/realm` |
| Lifetimes | access token 5m, SSO idle 30m, SSO max 10h, refresh rotation on | `modules/realm` |
| Events | user + admin events, 7-day DB retention, `json-audit` listener to SIEM | `modules/realm` + `image/extensions` |
| Required actions | VERIFY_EMAIL, UPDATE_PASSWORD, CONFIGURE_TOTP, UPDATE_PROFILE | `modules/realm` |
| Browser flow | `browser-step-up`: silver = password, gold = password + OTP | `modules/step-up-browser-flow` |
| Clients | PKCE S256 default, ROPC off, exact redirect URIs (enforced by preconditions) | `modules/client` |

Clients: `web-portal` (SPA, public), `mobile-app` (public, AppAuth), `admin-portal`
(confidential, **always MFA** via `minimum_acr = gold`), `orders-api` (resource server),
`batch-reports` (client credentials), `legacy-mobile-ropc` (deprecated, sunset 2027-03-31).

---

## Try it locally (about 10 minutes)

Needs Docker, Terraform >= 1.10, Python 3, jq.

```bash
make local-up        # builds the real image, starts Keycloak + Postgres
make local-tf        # applies realm/flows/clients with Terraform (local state)
make local-verify    # security baseline checks against the live realm
make pkce-demo       # do an auth code + PKCE login by hand
python3 scripts/pkce_demo.py --acr gold     # step-up: Keycloak asks for OTP
python3 scripts/pkce_demo.py --tamper       # wrong code_verifier -> rejected
scripts/ropc_demo.sh test.user '<pw>'       # see why ROPC is deprecated
make local-down
```

Admin console: http://localhost:8080 (admin / admin). The test user is `test.user` with the
password printed by `make local-tf`. It must change the password and enrol OTP on first
login, which exercises the required actions.

---

## Release and promotion flow

1. **Change the image** (extension, theme, Keycloak version) → PR → `ci.yml` builds, tests and scans it.
2. Merge, then tag: `git tag v26.8.2-r2 && git push origin v26.8.2-r2`.
   `release-image.yml` checks that the tag matches the Dockerfile version, runs the tests,
   builds, runs a Trivy scan, pushes to ECR and creates a GitHub release.
3. **Deploy**: Actions → `deploy` → `env=dev, image_tag=v26.8.2-r2`. Then stage, then prod,
   **with the same tag**. Stage and prod wait for GitHub Environment reviewers.
4. **Change Keycloak config** (flows, clients, policy) → PR → `terraform.yml` posts the plan for
   dev, stage and prod. Merging applies to dev. A manual run applies stage or prod after approval,
   applying **exactly the plan file that was reviewed**.
5. A **nightly drift check** plans every environment. A non-empty plan means someone clicked in the console.

## One-time setup

See `docs/runbooks/bootstrap.md` (state bucket, GitHub OIDC provider, `aws-infra` apply,
creating the `terraform` admin client, GitHub environments and variables).

## Docs

- `docs/oidc-guide.md`: auth code, PKCE, ROPC deprecation, token/session lifetimes, mobile migration
- `docs/terraform-guide.md`: modules, state, plan/apply discipline, provider quirks
- `docs/runbooks/`: bootstrap, upgrade, MFA rollout, credential-stuffing incident,
  user locked out / lost phone, add a client, signing key rotation, ROPC sunset
- `docs/interview-notes.md`: how to talk about this project in an interview

## What to replace for a real account

Account ID `214920156606`, region, VPC/subnet IDs, cluster names, hostnames
(`*.example.com`), ACM/WAF ARNs, GitHub repo `example-org/keycloak-platform`.
