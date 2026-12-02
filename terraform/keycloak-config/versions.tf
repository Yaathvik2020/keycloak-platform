terraform {
  required_version = ">= 1.10.0"

  backend "s3" {} # see env/<env>.backend.hcl (local dev swaps this via backend_override.tf)

  required_providers {
    keycloak = {
      source  = "keycloak/keycloak"
      version = "~> 5.7" # pin: provider upgrades have caused flow drift before
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

# Credentials come from the environment so nothing secret is in code:
#   CI   : KEYCLOAK_URL, KEYCLOAK_CLIENT_ID=terraform, KEYCLOAK_CLIENT_SECRET (from SSM)
#   local: KEYCLOAK_URL, KEYCLOAK_CLIENT_ID=admin-cli, KEYCLOAK_USER, KEYCLOAK_PASSWORD
provider "keycloak" {
  realm = "master"
}
