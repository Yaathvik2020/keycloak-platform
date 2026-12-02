output "alias" {
  # Depends on the last execution so a binding never points at a half-built flow
  value      = keycloak_authentication_flow.this.alias
  depends_on = [keycloak_authentication_execution.otp, keycloak_authentication_execution_config.level2_condition]
}
