Vendored, committed manifests for the pinned Keycloak Operator version.
Refresh during an upgrade (see docs/runbooks/upgrade.md):

    scripts/fetch-operator-manifests.sh 26.8.2
    git diff deploy/charts/keycloak-operator   # review CRD changes in the PR

Expected files after fetching:
- `keycloaks.k8s.keycloak.org-v1.yml`
- `keycloakrealmimports.k8s.keycloak.org-v1.yml`
- `../templates/operator.yaml`

Helm installs `crds/` only on first install and never upgrades them, so
`.github/workflows/deploy.yml` runs `kubectl apply --server-side` on this folder
before `helmfile apply`.
