############################################
# Realm: policies identical in every env
############################################
module "realm" {
  source = "./modules/realm"

  realm        = var.realm
  display_name = "RAC (${upper(var.env)})"
  brute_force  = var.brute_force
}

############################################
# Authentication: step-up browser flow
############################################
module "browser_flow" {
  source   = "./modules/step-up-browser-flow"
  realm_id = module.realm.realm_id
}

# PROVIDER QUIRK: a flow cannot be deleted while it is bound. To replace the flow:
#   1) add the new flow module, 2) point browser_flow at it and apply,
#   3) remove the old module in a SECOND apply.
resource "keycloak_authentication_bindings" "this" {
  realm_id     = module.realm.realm_id
  browser_flow = module.browser_flow.alias
}

############################################
# Groups / roles
############################################
resource "keycloak_role" "orders_read" {
  realm_id    = module.realm.realm_id
  client_id   = module.orders_api.id
  name        = "orders.read"
  description = "Read orders"
}

resource "keycloak_role" "orders_write" {
  realm_id    = module.realm.realm_id
  client_id   = module.orders_api.id
  name        = "orders.write"
  description = "Create / modify orders (step-up required by the API)"
}

resource "keycloak_group" "staff" {
  realm_id = module.realm.realm_id
  name     = "staff"
}

resource "keycloak_group_roles" "staff" {
  realm_id = module.realm.realm_id
  group_id = keycloak_group.staff.id
  role_ids = [keycloak_role.orders_read.id, keycloak_role.orders_write.id]
}
