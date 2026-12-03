# Standard OIDC client. Secure by default:
#   - authorization code flow only (implicit off)
#   - PKCE S256 on by default
#   - ROPC (direct access grants) OFF; turning it on requires a sunset date
#   - exact redirect URIs only (no wildcards)
#   - full scope off (tokens carry only roles explicitly mapped)

locals {
  extra_config = merge(
    var.minimum_acr != "" ? { "minimum.acr.value" = var.minimum_acr } : {},
    length(var.default_acr_values) > 0 ? { "default.acr.values" = join("##", var.default_acr_values) } : {},
    var.allow_ropc ? { "ropc.sunset.date" = var.ropc_sunset_date } : {},
  )
}

resource "keycloak_openid_client" "this" {
  realm_id    = var.realm_id
  client_id   = var.client_id
  name        = var.name
  description = var.description
  enabled     = true

  access_type                  = var.access_type
  standard_flow_enabled        = var.standard_flow_enabled
  implicit_flow_enabled        = false
  direct_access_grants_enabled = var.allow_ropc
  service_accounts_enabled     = var.service_accounts_enabled
  pkce_code_challenge_method   = var.standard_flow_enabled ? var.pkce_method : null
  full_scope_allowed           = false
  consent_required             = false

  valid_redirect_uris             = var.standard_flow_enabled ? var.valid_redirect_uris : null
  valid_post_logout_redirect_uris = var.standard_flow_enabled ? var.valid_post_logout_redirect_uris : null
  web_origins                     = var.standard_flow_enabled ? var.web_origins : null
  access_token_lifespan           = var.access_token_lifespan
  client_session_idle_timeout     = var.client_session_idle_timeout
  client_session_max_lifespan     = var.client_session_max_lifespan

  extra_config = local.extra_config

  lifecycle {
    precondition {
      condition     = alltrue([for u in var.valid_redirect_uris : !strcontains(u, "*")])
      error_message = "Wildcard redirect URIs are not allowed (${var.client_id})."
    }
    precondition {
      condition     = var.access_type != "PUBLIC" || !var.standard_flow_enabled || var.pkce_method == "S256"
      error_message = "PUBLIC clients must use PKCE S256 (${var.client_id})."
    }
    precondition {
      condition     = !var.allow_ropc || can(regex("^\\d{4}-\\d{2}-\\d{2}$", var.ropc_sunset_date))
      error_message = "allow_ropc = true requires ropc_sunset_date (YYYY-MM-DD) for ${var.client_id}. ROPC is deprecated."
    }
    precondition {
      condition     = !var.standard_flow_enabled || length(var.valid_redirect_uris) > 0
      error_message = "Redirect clients need at least one exact valid_redirect_uri (${var.client_id})."
    }
  }
}

# Put other clients (APIs) in this client's access token audience
resource "keycloak_openid_audience_protocol_mapper" "aud" {
  for_each = toset(var.audiences)

  realm_id                 = var.realm_id
  client_id                = keycloak_openid_client.this.id
  name                     = "aud-${each.value}"
  included_client_audience = each.value
  add_to_access_token      = true
  add_to_id_token          = false
}
