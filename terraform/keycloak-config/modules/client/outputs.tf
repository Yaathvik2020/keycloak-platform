output "id" { value = keycloak_openid_client.this.id }
output "client_id" { value = keycloak_openid_client.this.client_id }

output "client_secret" {
  value     = keycloak_openid_client.this.client_secret
  sensitive = true
}

output "service_account_user_id" {
  value = keycloak_openid_client.this.service_account_user_id
}
