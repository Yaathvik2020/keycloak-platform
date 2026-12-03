# Test user for dev/local only. Gets a random temporary password and
# must change it + enrol OTP on first login (exercises required actions).
resource "random_password" "test_user" {
  count   = var.create_test_user ? 1 : 0
  length  = 20
  special = true
}

resource "keycloak_user" "test_user" {
  count    = var.create_test_user ? 1 : 0
  realm_id = module.realm.realm_id

  username       = "test.user"
  email          = "test.user@example.com"
  email_verified = true
  first_name     = "Test"
  last_name      = "User"

  required_actions = ["UPDATE_PASSWORD", "CONFIGURE_TOTP"]

  initial_password {
    value     = random_password.test_user[0].result
    temporary = true
  }
}

resource "keycloak_user_groups" "test_user" {
  count     = var.create_test_user ? 1 : 0
  realm_id  = module.realm.realm_id
  user_id   = keycloak_user.test_user[0].id
  group_ids = [keycloak_group.staff.id]
}
