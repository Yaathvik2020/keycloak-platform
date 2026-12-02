bucket       = "example-tfstate-214920156606"
key          = "aws-infra/prod/terraform.tfstate"
region       = "us-east-1"
encrypt      = true
use_lockfile = true   # S3-native state locking (Terraform >= 1.10)
