output "realm" {
  value = module.realm.realm_name
}

output "browser_flow" {
  value = module.browser_flow.alias
}

output "clients" {
  value = {
    web_portal    = module.web_portal.client_id
    mobile_app    = module.mobile_app.client_id
    admin_portal  = module.admin_portal.client_id
    batch_reports = module.batch_reports.client_id
    orders_api    = module.orders_api.client_id
  }
}

output "test_user_password" {
  description = "terraform output -raw test_user_password (dev/local only)"
  value       = try(random_password.test_user[0].result, null)
  sensitive   = true
}
