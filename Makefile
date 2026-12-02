SHELL := /bin/bash
ENV ?= dev
TF_KC := terraform/keycloak-config

.PHONY: help local-up local-down local-tf local-verify pkce-demo test image tf-plan tf-apply lint

help: ## Show targets
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*?## "}{printf "  %-14s %s\n",$$1,$$2}'

# ---------- Local practice stack ----------
local-up: ## Build image and start Keycloak + Postgres on http://localhost:8080
	docker compose -f local/docker-compose.yml up -d --build
	@echo "Waiting for Keycloak..."; until curl -fs localhost:9000/health/ready >/dev/null; do sleep 3; done; echo "Ready: http://localhost:8080 (admin/admin)"

local-down: ## Stop local stack and delete its data
	docker compose -f local/docker-compose.yml down -v
	rm -f $(TF_KC)/backend_override.tf $(TF_KC)/terraform.local.tfstate*

local-tf: ## Apply the Keycloak config (realm, flows, clients) to the local stack
	cp local/backend_override.tf $(TF_KC)/backend_override.tf
	cd $(TF_KC) && \
	  KEYCLOAK_URL=http://localhost:8080 KEYCLOAK_CLIENT_ID=admin-cli KEYCLOAK_USER=admin KEYCLOAK_PASSWORD=admin \
	  bash -c 'terraform init -input=false -reconfigure && terraform apply -var-file=env/local.tfvars'
	@echo "Test user: test.user / $$(cd $(TF_KC) && terraform output -raw test_user_password)"

local-verify: ## Run the security baseline checks against the local realm
	KEYCLOAK_URL=http://localhost:8080 KEYCLOAK_CLIENT_ID=admin-cli KEYCLOAK_USER=admin KEYCLOAK_PASSWORD=admin \
	  scripts/verify-realm.sh rac

pkce-demo: ## Run an auth code + PKCE login by hand against the local stack
	python3 scripts/pkce_demo.py

# ---------- Build / test ----------
test: ## Gradle tests for the extensions
	cd image/extensions && gradle --no-daemon test

image: ## Build the production image locally
	docker build -t keycloak-platform:dev image

lint: ## fmt/validate Terraform, lint Helm
	terraform -chdir=terraform/aws-infra fmt -check -recursive
	terraform -chdir=$(TF_KC) fmt -check -recursive
	helm lint deploy/charts/keycloak

# ---------- Manual plan (CI does this normally) ----------
tf-plan: ## terraform plan for ENV=dev|stage|prod (needs AWS + Keycloak creds in env)
	cd $(TF_KC) && terraform init -input=false -reconfigure -backend-config=env/$(ENV).backend.hcl && \
	  terraform plan -var-file=env/$(ENV).tfvars -out=tfplan-$(ENV)
