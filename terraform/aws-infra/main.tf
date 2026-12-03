data "aws_caller_identity" "current" {}

data "aws_eks_cluster" "this" {
  name = var.eks_cluster_name
}

locals {
  account_id   = data.aws_caller_identity.current.account_id
  name         = "keycloak-${var.env}"
  ssm_prefix   = "/keycloak/${var.env}"
  oidc_issuer  = replace(data.aws_eks_cluster.this.identity[0].oidc[0].issuer, "https://", "")
  node_sg_id   = data.aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

########################################
# ECR (shared; created once from dev)
########################################
module "ecr" {
  source = "./modules/ecr"
  count  = var.create_ecr_repo ? 1 : 0
  name   = "keycloak"
}

########################################
# Aurora PostgreSQL for Keycloak
########################################
module "aurora" {
  source = "./modules/aurora"

  name                   = local.name
  vpc_id                 = var.vpc_id
  subnet_ids             = var.db_subnet_ids
  allowed_security_group = local.node_sg_id
  engine_version         = var.aurora_engine_version
  instance_class         = var.aurora_instance_class
  instance_count         = var.aurora_instance_count
  deletion_protection    = var.env == "prod"
  ssm_prefix             = local.ssm_prefix
}

########################################
# SSM parameters that are not DB creds
########################################
# Secret for the Keycloak "terraform" admin client. The value is set ONCE by an
# operator after creating the client (see docs/runbooks/bootstrap.md); Terraform
# only creates the placeholder and never overwrites it.
resource "aws_ssm_parameter" "terraform_client_secret" {
  name        = "${local.ssm_prefix}/terraform-client-secret"
  description = "Client secret of the master-realm 'terraform' service client"
  type        = "SecureString"
  value       = "CHANGE_ME"
  lifecycle { ignore_changes = [value] }
}

########################################
# IRSA: External Secrets Operator reads /keycloak/<env>/*
########################################
module "irsa_external_secrets" {
  source = "./modules/irsa"

  role_name        = "${local.name}-external-secrets"
  oidc_issuer      = local.oidc_issuer
  account_id       = local.account_id
  service_accounts = ["${var.keycloak_namespace}:external-secrets-keycloak"]
  policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:GetParameters", "ssm:GetParametersByPath"]
        Resource = "arn:aws:ssm:${var.region}:${local.account_id}:parameter${local.ssm_prefix}/*"
      },
      {
        Effect   = "Allow"
        Action   = ["kms:Decrypt"]
        Resource = "*"
        Condition = { StringEquals = { "kms:ViaService" = "ssm.${var.region}.amazonaws.com" } }
      }
    ]
  })
}

########################################
# GitHub Actions OIDC roles
########################################
module "github_ci" {
  source = "./modules/github-oidc"

  env         = var.env
  github_repo = var.github_repo
  sub_prefix  = var.github_oidc_sub_prefix != "" ? var.github_oidc_sub_prefix : "repo:${var.github_repo}"
  account_id  = local.account_id
  region      = var.region
  ssm_prefix  = local.ssm_prefix
  eks_cluster = var.eks_cluster_name

  deploy_cluster_admin = var.env == "dev"
}
