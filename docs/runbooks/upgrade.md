# Runbook: upgrade Keycloak (for example 26.6.x → 26.8.2)

Operator, server image and Terraform provider move together. Never skip stage.

## Prepare (PR)
1. Read the release notes and **upgrading guide** for every version in between. Look for breaking
   changes in config options, themes, SPIs used by `image/extensions`, and default changes
   (hashing, hostname, sessions).
2. Bump the version in:
   - `image/Dockerfile` → `ARG KEYCLOAK_VERSION`
   - `image/extensions/gradle.properties` → `keycloakVersion`
   - `deploy/environments/common.yaml` → `versions.keycloakOperator`
3. Vendor the operator: `scripts/fetch-operator-manifests.sh 26.8.2`. **Review the CRD diff** in the PR.
4. CI builds the image, compiles the extensions against the new SPI and runs the Trivy scan.
5. Merge, then tag `v26.8.2-r1`.

## Roll out
1. **dev:** deploy the tag. Check:
   - pod logs for provider-loading errors (`json-audit` and the AWS JDBC wrapper must load)
   - `make local-verify`-style checks: run `scripts/verify-realm.sh` against dev
   - a Terraform plan for dev, which should be empty (otherwise there's server-default drift to handle)
2. **stage:** deploy and run a **login load test** at peak traffic levels. Compare CPU and p95 login
   latency. A hashing default change once doubled login CPU after an upgrade.
3. **prod**, in a change window:
   1. **Manual Aurora cluster snapshot** (`aws rds create-db-cluster-snapshot …`). Schema migrations
      **cannot be undone**, so this snapshot is the only rollback.
   2. Deploy the tag. With `update.strategy: Auto`, the operator chooses: a rolling update for
      compatible patch releases, a full recreate (short downtime) for minor/major versions.
   3. Watch: `kubectl -n iam get keycloak keycloak -w`, the login error rate and the 5xx rate on the ALB.
   4. Run smoke tests (the deploy workflow does this) and a real login with MFA.

## Rollback
- Same Keycloak version, bad image (theme or extension bug): redeploy the previous tag.
- After a version change: scale the Keycloak CR to 0, **restore the snapshot** to a new cluster,
  point `db.host` at it and deploy the previous tag. Sessions created after the snapshot are lost.
