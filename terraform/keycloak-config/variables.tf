variable "env" { type = string }

variable "keycloak_url" {
  description = "Base URL of the Keycloak server for this environment"
  type        = string
}

variable "realm" {
  type    = string
  default = "rac"
}

variable "urls" {
  description = "Per-environment application URLs used for exact redirect URIs."
  type = object({
    portal       = string # customer SPA
    admin_portal = string # internal admin web app
    app_link     = string # mobile universal/app link domain
  })
}

variable "mobile_scheme" {
  type    = string
  default = "com.example.rac"
}

variable "brute_force" {
  type = object({
    max_login_failures         = number
    wait_increment_seconds     = number
    max_failure_wait_seconds   = number
    failure_reset_time_seconds = number
  })
  default = {
    max_login_failures         = 5
    wait_increment_seconds     = 60
    max_failure_wait_seconds   = 900
    failure_reset_time_seconds = 43200
  }
}

variable "enable_legacy_ropc_client" {
  description = "Old mobile app versions still using the password grant. Remove after sunset."
  type        = bool
  default     = false
}

variable "create_test_user" {
  description = "dev/local only"
  type        = bool
  default     = false
}

variable "enable_oidc_demo_client" {
  type    = bool
  default = false
}
