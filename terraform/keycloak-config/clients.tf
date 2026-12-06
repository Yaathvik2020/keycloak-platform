############################################
# Resource server (API) - no login flows, it only validates tokens
############################################
module "orders_api" {
  source   = "./modules/client"
  realm_id = module.realm.realm_id

  client_id             = "orders-api"
  name                  = "Orders API"
  access_type           = "CONFIDENTIAL"
  standard_flow_enabled = false
}

############################################
# Customer SPA - public client, auth code + PKCE
############################################
module "web_portal" {
  source   = "./modules/client"
  realm_id = module.realm.realm_id

  client_id   = "web-portal"
  name        = "Customer Portal"
  access_type = "PUBLIC"

  valid_redirect_uris             = ["${var.urls.portal}/callback", "${var.urls.portal}/silent-renew"]
  valid_post_logout_redirect_uris = ["${var.urls.portal}/"]
  web_origins                     = [var.urls.portal]

  default_acr_values = ["silver"] # payments page asks for acr_values=gold (step-up)
  audiences          = [module.orders_api.client_id]
}

resource "keycloak_openid_client_default_scopes" "web_portal" {
  realm_id       = module.realm.realm_id
  client_id      = module.web_portal.id
  default_scopes = ["acr", "basic", "profile", "email", "roles", "web-origins"]
}

############################################
# Mobile app - public client, auth code + PKCE via system browser (AppAuth)
############################################
module "mobile_app" {
  source   = "./modules/client"
  realm_id = module.realm.realm_id

  client_id   = "mobile-app"
  name        = "RAC Mobile"
  access_type = "PUBLIC"

  valid_redirect_uris = [
    "https://${var.urls.app_link}/oauth2/callback", # claimed https link (preferred)
    "${var.mobile_scheme}:/oauth2redirect",         # private-use scheme fallback
  ]
  valid_post_logout_redirect_uris = ["${var.mobile_scheme}:/logout"]
  web_origins                     = []

  client_session_idle_timeout = "720h" # long-lived mobile sessions via refresh tokens
  audiences                   = [module.orders_api.client_id]
}

############################################
# Internal admin portal - confidential, ALWAYS MFA (minimum acr gold)
############################################
module "admin_portal" {
  source   = "./modules/client"
  realm_id = module.realm.realm_id

  client_id   = "admin-portal"
  name        = "Internal Admin Portal"
  access_type = "CONFIDENTIAL"

  valid_redirect_uris             = ["${var.urls.admin_portal}/login/oauth2/code/keycloak"]
  valid_post_logout_redirect_uris = ["${var.urls.admin_portal}/"]
  web_origins                     = [var.urls.admin_portal]

  minimum_acr           = "gold"
  access_token_lifespan = "2m"
  audiences             = [module.orders_api.client_id]
}

############################################
# Machine-to-machine - client credentials
############################################
module "batch_reports" {
  source   = "./modules/client"
  realm_id = module.realm.realm_id

  client_id                = "batch-reports"
  name                     = "Nightly reports job"
  access_type              = "CONFIDENTIAL"
  standard_flow_enabled    = false
  service_accounts_enabled = true
  audiences                = [module.orders_api.client_id]
}

resource "keycloak_openid_client_service_account_role" "batch_reports_orders_read" {
  realm_id                = module.realm.realm_id
  service_account_user_id = module.batch_reports.service_account_user_id
  client_id               = module.orders_api.id
  role                    = keycloak_role.orders_read.name
}

############################################
# LEGACY: old mobile versions still on ROPC. Being migrated to mobile-app (PKCE).
# Track usage with: LOGIN events where client_id=legacy-mobile-ropc.
############################################
module "legacy_mobile_ropc" {
  source   = "./modules/client"
  count    = var.enable_legacy_ropc_client ? 1 : 0
  realm_id = module.realm.realm_id

  client_id             = "legacy-mobile-ropc"
  name                  = "Legacy mobile (ROPC) - DEPRECATED"
  description           = "DEPRECATED password grant. Sunset 2027-03-31. Do not add new consumers."
  access_type           = "PUBLIC"
  standard_flow_enabled = false
  allow_ropc            = true
  ropc_sunset_date      = "2027-03-31"
  access_token_lifespan = "5m"
}

module "oidc_demo" {
  source   = "./modules/client"
  count    = var.enable_oidc_demo_client ? 1 : 0
  realm_id = module.realm.realm_id

  client_id   = "oidc-demo"
  name        = "OIDC demo app (localhost)"
  access_type = "PUBLIC"

  valid_redirect_uris             = ["http://localhost:3000/callback"]
  valid_post_logout_redirect_uris = ["http://localhost:3000/"]
  web_origins                     = ["http://localhost:3000"]
}
