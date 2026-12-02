variable "role_name" { type = string }
variable "oidc_issuer" { type = string } # without https://
variable "account_id" { type = string }
variable "service_accounts" {
  description = "List of namespace:serviceaccount allowed to assume the role"
  type        = list(string)
}
variable "policy_json" { type = string }

resource "aws_iam_role" "this" {
  name = var.role_name
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = "arn:aws:iam::${var.account_id}:oidc-provider/${var.oidc_issuer}" }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${var.oidc_issuer}:aud" = "sts.amazonaws.com"
          "${var.oidc_issuer}:sub" = [for sa in var.service_accounts : "system:serviceaccount:${sa}"]
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "this" {
  role   = aws_iam_role.this.id
  policy = var.policy_json
}

output "role_arn" { value = aws_iam_role.this.arn }
