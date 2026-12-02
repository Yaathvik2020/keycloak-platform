output "aurora_writer_endpoint" {
  value = module.aurora.writer_endpoint
}

output "aurora_reader_endpoint" {
  value = module.aurora.reader_endpoint
}

output "ecr_repository_url" {
  value = try(module.ecr[0].repository_url, null)
}

output "external_secrets_role_arn" {
  description = "Annotate the external-secrets ServiceAccount with this (helmfile env values)."
  value       = module.irsa_external_secrets.role_arn
}

output "github_terraform_role_arn" {
  value = module.github_ci.terraform_role_arn
}

output "github_deploy_role_arn" {
  value = module.github_ci.deploy_role_arn
}

output "github_ecr_push_role_arn" {
  value = module.github_ci.ecr_push_role_arn
}
