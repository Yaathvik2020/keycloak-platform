# Three least-privilege roles assumed by GitHub Actions through OIDC (no static AWS keys):
#   ecr-push   : release-image.yml, only from tags v*
#   terraform  : terraform.yml, read TF state + read Keycloak client secret from SSM
#   deploy     : deploy.yml, describe EKS cluster (k8s RBAC is granted via EKS access entry)
#
# The token.actions.githubusercontent.com OIDC provider must already exist in the account.

variable "env" { type = string }
variable "github_repo" { type = string }

# OIDC "sub" prefix. Repos created after 2026-07-15 use the immutable format
# "repo:<owner>@<owner_id>/<repo>@<repo_id>"; older repos use "repo:<owner>/<repo>".
# Get yours with: gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix
variable "sub_prefix" { type = string }
variable "account_id" { type = string }
variable "region" { type = string }
variable "ssm_prefix" { type = string }
variable "eks_cluster" { type = string }

locals {
  provider_arn = "arn:aws:iam::${var.account_id}:oidc-provider/token.actions.githubusercontent.com"
}

data "aws_iam_policy_document" "trust_env" {
  # Only jobs that run in the matching GitHub *environment* (which has reviewers for prod)
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [local.provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "${var.sub_prefix}:environment:${var.env}",
        "${var.sub_prefix}:pull_request",        # plan on PRs
        "${var.sub_prefix}:ref:refs/heads/main", # plan jobs on main + nightly drift check
      ]
    }
  }
}

data "aws_iam_policy_document" "trust_tags" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [local.provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${var.sub_prefix}:ref:refs/tags/v*"]
    }
  }
}

# ---------- ECR push (only one, created with the dev stack) ----------
resource "aws_iam_role" "ecr_push" {
  count              = var.env == "dev" ? 1 : 0
  name               = "gha-keycloak-ecr-push"
  assume_role_policy = data.aws_iam_policy_document.trust_tags.json
}

resource "aws_iam_role_policy" "ecr_push" {
  count = var.env == "dev" ? 1 : 0
  role  = aws_iam_role.ecr_push[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = ["ecr:GetAuthorizationToken"], Resource = "*" },
      {
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability", "ecr:InitiateLayerUpload", "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload", "ecr:PutImage", "ecr:BatchGetImage", "ecr:DescribeImages"
        ]
        Resource = "arn:aws:ecr:${var.region}:${var.account_id}:repository/keycloak"
      }
    ]
  })
}

# ---------- Terraform (keycloak-config stack) ----------
resource "aws_iam_role" "terraform" {
  name               = "gha-keycloak-terraform-${var.env}"
  assume_role_policy = data.aws_iam_policy_document.trust_env.json
}

resource "aws_iam_role_policy" "terraform" {
  role = aws_iam_role.terraform.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject", "s3:ListBucket"]
        Resource = ["arn:aws:s3:::example-tfstate-${var.account_id}", "arn:aws:s3:::example-tfstate-${var.account_id}/keycloak-config/${var.env}/*"]
      },
      {
        Effect   = "Allow"
        Action   = ["ssm:GetParameter"]
        Resource = "arn:aws:ssm:${var.region}:${var.account_id}:parameter${var.ssm_prefix}/terraform-client-secret"
      },
      { Effect = "Allow", Action = ["kms:Decrypt"], Resource = "*" }
    ]
  })
}

# ---------- Deploy (helmfile) ----------
resource "aws_iam_role" "deploy" {
  name               = "gha-keycloak-deploy-${var.env}"
  assume_role_policy = data.aws_iam_policy_document.trust_env.json
}

resource "aws_iam_role_policy" "deploy" {
  role = aws_iam_role.deploy.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["eks:DescribeCluster"]
        Resource = "arn:aws:eks:${var.region}:${var.account_id}:cluster/${var.eks_cluster}"
      },
      {
        # deploy.yml checks the tag exists in ECR before rolling it out
        Effect   = "Allow"
        Action   = ["ecr:DescribeImages"]
        Resource = "arn:aws:ecr:${var.region}:${var.account_id}:repository/keycloak"
      }
    ]
  })
}

resource "aws_eks_access_entry" "deploy" {
  cluster_name  = var.eks_cluster
  principal_arn = aws_iam_role.deploy.arn
}

# The deploy installs CRDs, ClusterRoles (operator, External Secrets) and namespaced
# resources, so it needs cluster scope. stage/prod: deploy_cluster_admin = false gives
# namespace-scoped admin only; there a cluster admin installs the CRDs/operators once
# (or you bind a narrow ClusterRole for CRDs from your cluster bootstrap repo).
variable "deploy_cluster_admin" {
  type    = bool
  default = false
}

resource "aws_eks_access_policy_association" "deploy_cluster" {
  count         = var.deploy_cluster_admin ? 1 : 0
  cluster_name  = var.eks_cluster
  principal_arn = aws_iam_role.deploy.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
  access_scope { type = "cluster" }
  depends_on = [aws_eks_access_entry.deploy]
}

resource "aws_eks_access_policy_association" "deploy" {
  count         = var.deploy_cluster_admin ? 0 : 1
  cluster_name  = var.eks_cluster
  principal_arn = aws_iam_role.deploy.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSAdminPolicy"
  access_scope {
    type       = "namespace"
    namespaces = ["iam", "external-secrets"]
  }
  depends_on = [aws_eks_access_entry.deploy]
}

output "ecr_push_role_arn" { value = try(aws_iam_role.ecr_push[0].arn, null) }
output "terraform_role_arn" { value = aws_iam_role.terraform.arn }
output "deploy_role_arn" { value = aws_iam_role.deploy.arn }
