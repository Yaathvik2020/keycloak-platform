# One realm with every security setting we want identical across environments
# ("policy parity"). Environments may only change values exposed as variables.

resource "keycloak_realm" "this" {
  realm        = var.realm
  enabled      = true
  display_name = var.display_name
  login_theme  = var.login_theme

  # ---- Login behaviour ----
  registration_allowed     = false
  login_with_email_allowed = true
  duplicate_emails_allowed = false
  reset_password_allowed   = true
  remember_me              = false
  verify_email             = true
  ssl_required             = "external"

  # ---- Password policy ----
  password_policy = var.password_policy

  # ---- Token & session lifetimes ----
  access_token_lifespan        = var.lifetimes.access_token
  access_code_lifespan         = "1m"
  sso_session_idle_timeout     = var.lifetimes.sso_idle
  sso_session_max_lifespan     = var.lifetimes.sso_max
  offline_session_idle_timeout = var.lifetimes.offline_idle
  revoke_refresh_token         = true # refresh token rotation
  refresh_token_max_reuse      = 0

  # ---- OTP policy (authenticator apps) ----
  otp_policy {
    type              = "totp"
    algorithm         = "HmacSHA1" # widest authenticator-app compatibility
    digits            = 6
    period            = 30
    look_ahead_window = 1
  }

  # ---- Brute force + security headers ----
  security_defenses {
    headers {
      x_frame_options                     = "DENY"
      content_security_policy             = "frame-src 'self'; frame-ancestors 'self'; object-src 'none';"
      x_content_type_options              = "nosniff"
      x_robots_tag                        = "none"
      strict_transport_security           = "max-age=31536000; includeSubDomains"
      referrer_policy                     = "no-referrer"
    }
    brute_force_detection {
      permanent_lockout                = false # permanent lockout = DoS weapon for credential stuffers
      max_login_failures               = var.brute_force.max_login_failures
      wait_increment_seconds           = var.brute_force.wait_increment_seconds
      max_failure_wait_seconds         = var.brute_force.max_failure_wait_seconds
      failure_reset_time_seconds       = var.brute_force.failure_reset_time_seconds
      quick_login_check_milli_seconds  = 1000
      minimum_quick_login_wait_seconds = 60
    }
  }

  # ---- Step-up: ACR name -> Level of Authentication ----
  attributes = {
    "acr.loa.map" = jsonencode(var.acr_loa_map)
  }
}

# ---- Events (short DB retention; long-term audit goes to SIEM via json-audit listener) ----
resource "keycloak_realm_events" "this" {
  realm_id = keycloak_realm.this.id

  events_enabled               = true
  events_expiration            = var.events_expiration_seconds
  admin_events_enabled         = true
  admin_events_details_enabled = true
  events_listeners             = var.event_listeners
  enabled_event_types          = var.enabled_event_types
}

# ---- Required actions ----
resource "keycloak_required_action" "this" {
  for_each = var.required_actions

  realm_id       = keycloak_realm.this.id
  alias          = each.key
  enabled        = each.value.enabled
  default_action = each.value.default_action
  priority       = each.value.priority
}
