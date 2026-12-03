# Child modules must declare non-HashiCorp providers themselves; otherwise
# Terraform assumes "hashicorp/keycloak", which does not exist.
terraform {
  required_providers {
    keycloak = {
      source = "keycloak/keycloak"
    }
  }
}
