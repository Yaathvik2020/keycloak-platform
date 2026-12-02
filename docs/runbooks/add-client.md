# Runbook: onboard a new application (redirect client)

1. The app team supplies: app type (SPA / mobile / server / machine), exact redirect URIs per
   environment, post-logout URIs, which APIs it calls, and whether it needs MFA always or step-up.
2. Add a module call in `terraform/keycloak-config/clients.tf`:
   ```hcl
   module "billing_web" {
     source   = "./modules/client"
     realm_id = module.realm.realm_id

     client_id                       = "billing-web"
     access_type                     = "PUBLIC"
     valid_redirect_uris             = ["${var.urls.portal}/billing/callback"]
     valid_post_logout_redirect_uris = ["${var.urls.portal}/billing/"]
     web_origins                     = [var.urls.portal]
     audiences                       = ["orders-api"]
   }
   ```
   PKCE S256, ROPC off and no wildcards come from the module. Preconditions block unsafe values.
3. Open a PR and review the plan for all environments. Merge (dev), then run stage and prod.
4. For confidential clients: the app gets its secret from SSM or Secrets Manager. Never paste it in chat or tickets.
5. Give the app team the issuer `https://auth.<env>.example.com/realms/rac` and link `docs/oidc-guide.md`.
