#!/usr/bin/env bash
# Bring every pinned version in this repo up to the latest release.
# Never downgrades: a pin is only changed when the latest version is NEWER.
#
#   scripts/update-versions.sh                     # dry run: show current vs latest
#   scripts/update-versions.sh --apply             # write the changes
#   scripts/update-versions.sh --apply --include-db-major   # also move Aurora to a new MAJOR version
#
# Needs: gh (logged in), curl, jq, aws (for Aurora), sort -V.
# Sources: GitHub releases, Maven Central, Terraform registry, AWS RDS API.
set -u   # no -e/pipefail: a missing pin or failed lookup is reported, not fatal
cd "$(dirname "$0")/.."

APPLY=false; DB_MAJOR=false
for a in "$@"; do
  case "$a" in --apply) APPLY=true ;; --include-db-major) DB_MAJOR=true ;; *) echo "unknown arg $a"; exit 2 ;; esac
done

WF=.github/workflows
CHANGED=0
REGION="${AWS_REGION:-us-east-1}"

gh_tag()     { gh api "repos/$1/releases/latest" --jq .tag_name 2>/dev/null; }
# numeric part only: "v1.2.3" / "helm-chart-1.2.3" -> "1.2.3"
gh_latest()  { gh_tag "$1" | grep -oE '[0-9]+(\.[0-9]+)+' | head -1; }
strip_v()    { sed 's/^v//'; }
major()      { echo "$1" | strip_v | cut -d. -f1; }
# true if $2 is a strictly newer version than $1
is_newer()   { [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1)" = "$2" ]; }
maven_latest() { # group artifact -> <release> from maven-metadata.xml
  curl -fsS "https://repo1.maven.org/maven2/$(echo "$1" | tr . /)/$2/maven-metadata.xml" \
    | grep -o '<release>[^<]*' | sed 's/<release>//'
}
tf_latest()  { curl -fsS "https://registry.terraform.io/v1/providers/$1" | jq -r .version; }

row() { printf "  %-38s %-16s -> %-16s %s\n" "$1" "$2" "$3" "$4"; }
change() { # name current latest sed-expression files...
  local name=$1 cur=$2 new=$3 expr=$4; shift 4
  if [ -z "$new" ] || [ "$new" = "null" ]; then row "$name" "$cur" "?" "(lookup failed, skipped)"; return; fi
  if is_newer "$cur" "$new"; then
    row "$name" "$cur" "$new" "UPDATE"
    CHANGED=$((CHANGED+1))
    $APPLY && sed -i -E "$expr" "$@"
  else
    row "$name" "$cur" "$new" "ok"
  fi
}

echo "== GitHub Actions (major version tags) =="
for spec in \
  "actions/checkout|actions/checkout" \
  "actions/setup-java|actions/setup-java" \
  "gradle/actions/setup-gradle|gradle/actions" \
  "aws-actions/configure-aws-credentials|aws-actions/configure-aws-credentials" \
  "aws-actions/amazon-ecr-login|aws-actions/amazon-ecr-login" \
  "docker/setup-buildx-action|docker/setup-buildx-action" \
  "docker/build-push-action|docker/build-push-action" \
  "hashicorp/setup-terraform|hashicorp/setup-terraform" \
  "actions/upload-artifact|actions/upload-artifact" \
  "actions/download-artifact|actions/download-artifact" \
  "actions/github-script|actions/github-script" \
  "softprops/action-gh-release|softprops/action-gh-release" \
  "azure/setup-helm|azure/setup-helm" \
  "terraform-linters/setup-tflint|terraform-linters/setup-tflint"; do
  uses=${spec%%|*}; repo=${spec##*|}
  cur=$(grep -ho "uses: $uses@v[0-9]*" $WF/*.yml | head -1 | sed 's/.*@v//')
  [ -z "$cur" ] && continue
  new=$(major "$(gh_latest "$repo")")
  change "$uses" "$cur" "$new" "s#(uses: ${uses//\//\\/})@v[0-9][0-9.]*#\1@v$new#g" $WF/*.yml
done

echo "== trivy-action (pinned to a commit SHA) =="
TTAG=$(gh_tag aquasecurity/trivy-action)
TCUR=$(grep -ho 'trivy-action@[^ ]*  # v[0-9.]*' $WF/*.yml | head -1 | sed 's/.*# v//')
TCUR=${TCUR:-0}
if is_newer "$TCUR" "$(echo "$TTAG" | strip_v)"; then
  TSHA=$(gh api "repos/aquasecurity/trivy-action/commits/$TTAG" --jq .sha)
  row "aquasecurity/trivy-action" "$TCUR" "$TTAG" "UPDATE (sha ${TSHA:0:12})"
  CHANGED=$((CHANGED+1))
  $APPLY && sed -i -E "s#(uses: aquasecurity/trivy-action@).*#\1$TSHA  \# $TTAG#" $WF/*.yml
else row "aquasecurity/trivy-action" "$TCUR" "$TTAG" "ok"; fi

echo "== CLI tools used in CI =="
cur=$(grep -ho 'terraform_version: "[0-9.]*"' $WF/*.yml | head -1 | grep -o '[0-9.]*[0-9]')
new=$(gh_latest hashicorp/terraform | strip_v)
change "terraform" "$cur" "$new" "s#terraform_version: \"[0-9.]+\"#terraform_version: \"$new\"#g" $WF/*.yml

cur=$(grep -ho 'helmfile/releases/download/v[0-9.]*' $WF/*.yml | head -1 | sed 's/.*\/v//')
new=$(gh_latest helmfile/helmfile | strip_v)
change "helmfile" "$cur" "$new" "s#helmfile/releases/download/v[0-9.]+/helmfile_[0-9.]+_#helmfile/releases/download/v$new/helmfile_${new}_#g" $WF/*.yml

cur=$(grep -ho 'version: v[0-9][0-9.]*' $WF/*.yml | head -1 | sed 's/version: v//')
new=$(gh_latest helm/helm | strip_v)
change "helm" "${cur:-0}" "$new" "s#with: \{ version: v[0-9.]+ \}.*#with: { version: v$new }#g" $WF/*.yml
if $APPLY && [ -n "$new" ] && [ "$(major "$new")" -ge 4 ]; then
  # Helm 4 verifies plugin signatures; helm-diff is not signed.
  sed -i -E 's#helm plugin install https://github.com/databus23/helm-diff$#helm plugin install https://github.com/databus23/helm-diff --verify=false#' $WF/deploy.yml
fi

cur=$(grep -ho 'gradle-version: "[0-9.]*"' $WF/*.yml | head -1 | grep -o '[0-9][0-9.]*')
new=$(gh_latest gradle/gradle | strip_v)
change "gradle (CI)" "$cur" "$new" "s#gradle-version: \"[0-9.]+\"#gradle-version: \"$new\"#g" $WF/*.yml
cur=$(grep -o 'GRADLE_IMAGE=gradle:[0-9.]*' image/Dockerfile | sed 's/.*://')
change "gradle (Dockerfile)" "$cur" "$new" "s#GRADLE_IMAGE=gradle:[0-9.]+-jdk#GRADLE_IMAGE=gradle:${new}-jdk#" image/Dockerfile

echo "== Keycloak =="
KC_CUR=$(grep -E '^ARG KEYCLOAK_VERSION=' image/Dockerfile | cut -d= -f2)
KC_NEW=$(maven_latest org.keycloak keycloak-core)
if is_newer "$KC_CUR" "$KC_NEW"; then
  row "keycloak (server+operator)" "$KC_CUR" "$KC_NEW" "UPDATE"
  CHANGED=$((CHANGED+1))
  if $APPLY; then
    sed -i "s/^ARG KEYCLOAK_VERSION=.*/ARG KEYCLOAK_VERSION=$KC_NEW/" image/Dockerfile
    sed -i "s/^keycloakVersion=.*/keycloakVersion=$KC_NEW/" image/extensions/gradle.properties
    sed -i -E "s/keycloakOperator: \"[0-9.]+\"/keycloakOperator: \"$KC_NEW\"/; s/tag: v[0-9.]+-r[0-9]+/tag: v$KC_NEW-r1/" deploy/environments/common.yaml
    sed -i -E "s/(appVersion: )\"[0-9.]+\"/\1\"$KC_NEW\"/" deploy/charts/keycloak/Chart.yaml
    scripts/fetch-operator-manifests.sh "$KC_NEW"
  fi
else row "keycloak (server+operator)" "$KC_CUR" "$KC_NEW" "ok"; fi

echo "== Java / Maven dependencies (image/extensions) =="
P=image/extensions/gradle.properties; B=image/extensions/build.gradle.kts
cur=$(grep '^awsJdbcWrapperVersion=' $P | cut -d= -f2)
new=$(maven_latest software.amazon.jdbc aws-advanced-jdbc-wrapper)
change "aws-advanced-jdbc-wrapper" "$cur" "$new" "s#^awsJdbcWrapperVersion=.*#awsJdbcWrapperVersion=$new#" $P
cur=$(grep -o 'junit-bom:[0-9.A-Za-z-]*' $B | cut -d: -f2)
new=$(maven_latest org.junit junit-bom)
change "junit-bom" "$cur" "$new" "s#junit-bom:[0-9.A-Za-z-]+#junit-bom:$new#" $B
cur=$(grep -o 'jboss-logging:[0-9.A-Za-z]*' $B | head -1 | cut -d: -f2)
new=$(maven_latest org.jboss.logging jboss-logging)
change "jboss-logging" "$cur" "$new" "s#jboss-logging:[0-9.A-Za-z]+#jboss-logging:$new#g" $B

echo "== Helm charts =="
cur=$(grep -o 'externalSecrets: "[0-9.]*"' deploy/environments/common.yaml | grep -o '[0-9][0-9.]*')
new=$(gh_latest external-secrets/external-secrets | strip_v)
change "external-secrets chart" "$cur" "$new" "s#externalSecrets: \"[0-9.]+\"#externalSecrets: \"$new\"#" deploy/environments/common.yaml

echo "== Terraform providers (constraint ~> MAJOR.MINOR) =="
for spec in "hashicorp/aws|aws" "hashicorp/random|random" "keycloak/keycloak|keycloak"; do
  src=${spec%%|*}
  new=$(tf_latest "$src" | cut -d. -f1-2)
  for f in $(grep -rl "source *= *\"$src\"" terraform --include=*.tf); do
    cur=$(grep -A2 "source *= *\"$src\"" "$f" | grep -o '~> [0-9.]*' | head -1 | sed 's/~> //')
    [ -z "$cur" ] && cur=$(grep -o "source *= *\"$src\", version *= *\"~> [0-9.]*" "$f" | sed 's/.*~> //')
    esc=$(echo "$src" | sed 's#/#\\/#')
    # same line ({ source = "...", version = "~> x" }) or the line after (multi-line block)
    change "$src ($f)" "${cur:-0}" "$new" "/\"$esc\"/{s#(~> )[0-9.]+#\1$new#;t;n;s#(~> )[0-9.]+#\1$new#}" "$f"
  done
done

echo "== Aurora PostgreSQL engine ($REGION) =="
DBF=terraform/aws-infra/variables.tf
cur=$(grep -A3 'variable "aurora_engine_version"' $DBF | grep -o '"[0-9][0-9.]*"' | tr -d '"')
all=$(aws rds describe-db-engine-versions --engine aurora-postgresql --region "$REGION" \
        --query 'DBEngineVersions[].EngineVersion' --output text | tr '\t' '\n' | grep -v limitless | sort -V)
same_major=$(echo "$all" | grep "^$(major "$cur")\." | tail -1)
newest=$(echo "$all" | tail -1)
change "aurora-postgresql (minor)" "$cur" "$same_major" "s#default = \"$cur\"#default = \"$same_major\"#" $DBF
if is_newer "$(major "$cur")" "$(major "$newest")"; then
  if $DB_MAJOR; then
    change "aurora-postgresql (MAJOR)" "$same_major" "$newest" "s#default = \"[0-9.]+\"( *)\$#default = \"$newest\"\1#" $DBF
  else
    row "aurora-postgresql (MAJOR)" "$same_major" "$newest" "available: re-run with --include-db-major (check Keycloak's supported DB versions first)"
  fi
fi
# a version set in env/*.tfvars overrides the default: keep those in step too
if $APPLY; then
  target=$(grep -A3 'variable "aurora_engine_version"' $DBF | grep -o '"[0-9][0-9.]*"' | tr -d '"')
  sed -i -E "s#^aurora_engine_version *= *\"[0-9.]+\"#aurora_engine_version = \"$target\"#" terraform/aws-infra/env/*.tfvars
fi

echo
echo "Kept on purpose: Java 21 (the JDK inside the Keycloak image; extensions must match it)."
echo "Not managed here: EKS cluster version (owned by the cluster)."
echo
if [ $CHANGED -eq 0 ]; then echo "Everything is already on the latest version."; exit 0; fi
if $APPLY; then
  echo "$CHANGED update(s) written. Next:"
  echo "  git diff --stat"
  echo "  (cd terraform/aws-infra && terraform init -upgrade -backend-config=env/dev.backend.hcl && terraform plan -var-file=env/dev.tfvars)"
  echo "  commit, push, and release a NEW image tag (ECR tags are immutable)."
else
  echo "$CHANGED update(s) available. Run again with --apply to write them."
fi
