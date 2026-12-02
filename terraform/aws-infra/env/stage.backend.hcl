bucket       = "example-tfstate-111122223333"
key          = "aws-infra/stage/terraform.tfstate"
region       = "us-east-1"
encrypt      = true
use_lockfile = true   # S3-native state locking (Terraform >= 1.10)
