variable "env" {
  description = "dev | stage | prod"
  type        = string
  validation {
    condition     = contains(["dev", "stage", "prod"], var.env)
    error_message = "env must be dev, stage or prod."
  }
}

variable "region" {
  type    = string
  default = "us-east-1"
}

# The EKS cluster and VPC are owned by the platform/network team; we only look them up.
variable "eks_cluster_name" { type = string }
variable "vpc_id" { type = string }
variable "db_subnet_ids" { type = list(string) }

variable "aurora_engine_version" {
  type    = string
  default = "16.15"
}

variable "aurora_instance_class" {
  type    = string
  default = "db.r7g.large"
}

variable "aurora_instance_count" {
  description = "1 writer + N-1 readers. Use >= 2 in prod for Multi-AZ failover."
  type        = number
  default     = 2
}

variable "create_ecr_repo" {
  description = "ECR is shared across environments: create it only from the dev stack."
  type        = bool
  default     = false
}

variable "github_repo" {
  description = "owner/repo allowed to assume the CI roles via GitHub OIDC"
  type        = string
  default     = "Yaathvik2020/keycloak-platform"
}

variable "keycloak_namespace" {
  type    = string
  default = "iam"
}

variable "github_oidc_sub_prefix" {
  description = "OIDC sub prefix of the GitHub repo. Empty = classic \"repo:<github_repo>\". New repos (after 2026-07-15) need the immutable form: gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix"
  type        = string
  default     = ""
}
