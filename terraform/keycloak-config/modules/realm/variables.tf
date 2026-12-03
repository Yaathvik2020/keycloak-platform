variable "realm" { type = string }
variable "display_name" { type = string }

variable "login_theme" {
  type    = string
  default = "company"
}

variable "password_policy" {
  description = "Keycloak password policy string"
  type        = string
  default     = "length(12) and maxLength(128) and upperCase(1) and lowerCase(1) and digits(1) and specialChars(1) and notUsername and notEmail and passwordHistory(5)"
}

variable "lifetimes" {
  description = "Realm-wide token/session lifetimes. Clients may override access token lifespan."
  type = object({
    access_token = string
    sso_idle     = string
    sso_max      = string
    offline_idle = string
  })
  default = {
    access_token = "5m"
    sso_idle     = "30m"
    sso_max      = "10h"
    offline_idle = "720h"
  }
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

variable "acr_loa_map" {
  description = "ACR value -> level. Apps request step-up with acr_values=gold."
  type        = map(number)
  default     = { silver = 1, gold = 2 }
}

variable "events_expiration_seconds" {
  type    = number
  default = 604800 # 7 days in DB
}

variable "event_listeners" {
  type    = list(string)
  default = ["jboss-logging", "json-audit"]
}

variable "enabled_event_types" {
  type = list(string)
  default = [
    "LOGIN", "LOGIN_ERROR", "LOGOUT", "LOGOUT_ERROR",
    "CODE_TO_TOKEN", "CODE_TO_TOKEN_ERROR",
    "REFRESH_TOKEN_ERROR", "CLIENT_LOGIN", "CLIENT_LOGIN_ERROR",
    "UPDATE_PASSWORD", "UPDATE_PASSWORD_ERROR",
    "UPDATE_TOTP", "REMOVE_TOTP", "UPDATE_CREDENTIAL", "REMOVE_CREDENTIAL",
    "RESET_PASSWORD", "RESET_PASSWORD_ERROR",
    "SEND_RESET_PASSWORD", "VERIFY_EMAIL", "USER_DISABLED_BY_TEMPORARY_LOCKOUT",
  ]
}

variable "required_actions" {
  description = "alias => settings. default_action=true forces it on every NEW user."
  type = map(object({
    enabled        = bool
    default_action = bool
    priority       = number
  }))
  default = {
    VERIFY_EMAIL         = { enabled = true, default_action = false, priority = 10 }
    UPDATE_PASSWORD      = { enabled = true, default_action = false, priority = 20 }
    CONFIGURE_TOTP       = { enabled = true, default_action = false, priority = 30 }
    UPDATE_PROFILE       = { enabled = true, default_action = false, priority = 40 }
    TERMS_AND_CONDITIONS = { enabled = false, default_action = false, priority = 50 }
  }
}
