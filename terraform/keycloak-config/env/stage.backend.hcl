bucket       = "example-tfstate-111122223333"
key          = "keycloak-config/stage/terraform.tfstate"
region       = "ap-south-1"
encrypt      = true
use_lockfile = true   # S3-native state locking (Terraform >= 1.10)
