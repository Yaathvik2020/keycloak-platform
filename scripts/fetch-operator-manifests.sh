#!/usr/bin/env bash
# Vendor the Keycloak Operator CRDs + Deployment for a pinned version into the
# local Helm chart. Run by helmfile's prepare hook and by the upgrade runbook.
#   scripts/fetch-operator-manifests.sh 26.8.2
set -euo pipefail

VERSION="${1:?usage: $0 <keycloak-version>}"
BASE="https://raw.githubusercontent.com/keycloak/keycloak-k8s-resources/${VERSION}/kubernetes"
CHART_DIR="$(cd "$(dirname "$0")/../deploy/charts/keycloak-operator" && pwd)"

mkdir -p "${CHART_DIR}/crds" "${CHART_DIR}/templates"

for crd in keycloaks.k8s.keycloak.org-v1.yml keycloakrealmimports.k8s.keycloak.org-v1.yml; do
  curl -fsSL "${BASE}/${crd}" -o "${CHART_DIR}/crds/${crd}"
done

# The upstream operator manifest hardcodes namespace "keycloak" in its RBAC subjects;
# templating it lets the chart install into any namespace.
curl -fsSL "${BASE}/kubernetes.yml" \
  | sed 's/namespace: keycloak$/namespace: {{ .Release.Namespace }}/' \
  > "${CHART_DIR}/templates/operator.yaml"

sed -i.bak "s/^appVersion:.*/appVersion: \"${VERSION}\"/" "${CHART_DIR}/Chart.yaml" && rm -f "${CHART_DIR}/Chart.yaml.bak"
echo "Keycloak operator ${VERSION} manifests vendored into ${CHART_DIR}"
