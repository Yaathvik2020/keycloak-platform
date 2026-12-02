# Terraform guide

## Two stacks, separate state

| Stack | Owns | State key | Applied by |
|---|---|---|---|
| `terraform/aws-infra` | Aurora, ECR, SSM, IRSA, GitHub OIDC roles | `aws-infra/<env>/terraform.tfstate` | Platform admins (rare changes) |
| `terraform/keycloak-config` | Realm, flows, required actions, clients, roles | `keycloak-config/<env>/terraform.tfstate` | `terraform.yml` workflow |

They are separate because they change at different speeds and need different permissions.
A bad client change should never be able to touch the database.

State lives in S3 with encryption and S3-native locking (`use_lockfile = true`).
Each environment has its own key, and you select it with
`-backend-config=env/<env>.backend.hcl`.

## Plan and apply discipline

1. Nobody changes Keycloak in the console in stage or prod. Only the `terraform` service client and
   break-glass admins have admin rights.
2. Every change goes through a PR. CI posts the plan for **all three** environments, so reviewers
   see the impact on prod before merging.
3. The apply job applies the **saved plan file** from the plan job (`terraform apply tfplan`),
   so what was reviewed is exactly what runs.
4. `-detailed-exitcode` drives the nightly drift check (exit code 2 = changes = drift).
5. `concurrency` in the workflow plus the S3 lock mean no two applies run on one environment at once.
6. Read every plan for `destroy` or `forces replacement` on flows and clients. Replacing a client
   **changes its secret** and breaks the app.

## Policy parity

Environments differ only in `env/<env>.tfvars`: URLs, the legacy-client flag and the test user.
Password policy, brute force, lifetimes, events and flows come from module defaults, so
they **cannot** drift apart between environments.

## Keycloak provider quirks (learned the hard way)

- **Execution order** follows creation order. The `depends_on` chain in
  `modules/step-up-browser-flow` keeps OTP after the password form when the flow is recreated.
- **A bound flow can't be deleted.** To replace one: create the new flow, re-bind it and apply,
  then delete the old one in a second apply.
- **Built-in flows** (`browser`, `direct grant`) are never edited. Copy them and bind the copy.
- **Pin the provider** (`~> 5.7`). Read the changelog before bumping. A provider upgrade once
  showed a large diff on flow requirements that wasn't a real change.
- **Client secrets** are in state. Treat the state bucket as secret (encryption, tight IAM).
- **Imports:** to adopt something created by hand, use
  `terraform import 'module.web_portal.keycloak_openid_client.this' rac/<client-uuid>`, then
  make the code match until the plan is empty.
- After a **Keycloak upgrade**, run a plan. New server defaults can show up as drift.
