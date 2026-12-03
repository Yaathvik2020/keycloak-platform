terraform {
  required_version = ">= 1.9.0"

  # Partial config: bucket/key/region come from env/<env>.backend.hcl
  backend "s3" {}

  required_providers {
    aws    = { source = "hashicorp/aws", version = "~> 6.74" }
    random = { source = "hashicorp/random", version = "~> 3.9" }
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project     = "keycloak-platform"
      Environment = var.env
      ManagedBy   = "terraform"
    }
  }
}
