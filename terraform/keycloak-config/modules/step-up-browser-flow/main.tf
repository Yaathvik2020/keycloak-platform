# Browser flow with step-up authentication (Level of Authentication).
#
#   <alias>                                   (top level)
#   ├── Cookie                         ALTERNATIVE
#   └── <alias>-forms                  ALTERNATIVE
#       ├── <alias>-level1             CONDITIONAL
#       │   ├── Condition - LoA = 1    REQUIRED   (max age: level1_max_age)
#       │   └── Username Password Form REQUIRED
#       └── <alias>-level2             CONDITIONAL
#           ├── Condition - LoA = 2    REQUIRED   (max age: level2_max_age)
#           └── OTP Form               REQUIRED   (users without OTP are sent to CONFIGURE_TOTP)
#
# PROVIDER QUIRK: Keycloak orders executions by creation order. The depends_on chain
# below is what keeps the order stable when the flow is created in a new environment.
# Never remove it.

resource "keycloak_authentication_flow" "this" {
  realm_id    = var.realm_id
  alias       = var.alias
  description = "Browser flow with step-up (silver=password, gold=password+OTP). Managed by Terraform."
}

resource "keycloak_authentication_execution" "cookie" {
  realm_id          = var.realm_id
  parent_flow_alias = keycloak_authentication_flow.this.alias
  authenticator     = "auth-cookie"
  requirement       = "ALTERNATIVE"
}

resource "keycloak_authentication_subflow" "forms" {
  realm_id          = var.realm_id
  parent_flow_alias = keycloak_authentication_flow.this.alias
  alias             = "${var.alias}-forms"
  provider_id       = "basic-flow"
  requirement       = "ALTERNATIVE"
  depends_on        = [keycloak_authentication_execution.cookie]
}

# ---------------- Level 1: password ----------------
resource "keycloak_authentication_subflow" "level1" {
  realm_id          = var.realm_id
  parent_flow_alias = keycloak_authentication_subflow.forms.alias
  alias             = "${var.alias}-level1"
  provider_id       = "basic-flow"
  requirement       = "CONDITIONAL"
}

resource "keycloak_authentication_execution" "level1_condition" {
  realm_id          = var.realm_id
  parent_flow_alias = keycloak_authentication_subflow.level1.alias
  authenticator     = "conditional-level-of-authentication"
  requirement       = "REQUIRED"
}

resource "keycloak_authentication_execution_config" "level1_condition" {
  realm_id     = var.realm_id
  execution_id = keycloak_authentication_execution.level1_condition.id
  alias        = "${var.alias}-loa1"
  config = {
    "loa-condition-level" = "1"
    "loa-max-age"         = tostring(var.level1_max_age_seconds)
  }
}

resource "keycloak_authentication_execution" "password" {
  realm_id          = var.realm_id
  parent_flow_alias = keycloak_authentication_subflow.level1.alias
  authenticator     = "auth-username-password-form"
  requirement       = "REQUIRED"
  depends_on        = [keycloak_authentication_execution.level1_condition]
}

# ---------------- Level 2: OTP ----------------
resource "keycloak_authentication_subflow" "level2" {
  realm_id          = var.realm_id
  parent_flow_alias = keycloak_authentication_subflow.forms.alias
  alias             = "${var.alias}-level2"
  provider_id       = "basic-flow"
  requirement       = "CONDITIONAL"
  depends_on        = [keycloak_authentication_subflow.level1, keycloak_authentication_execution.password]
}

resource "keycloak_authentication_execution" "level2_condition" {
  realm_id          = var.realm_id
  parent_flow_alias = keycloak_authentication_subflow.level2.alias
  authenticator     = "conditional-level-of-authentication"
  requirement       = "REQUIRED"
}

resource "keycloak_authentication_execution_config" "level2_condition" {
  realm_id     = var.realm_id
  execution_id = keycloak_authentication_execution.level2_condition.id
  alias        = "${var.alias}-loa2"
  config = {
    "loa-condition-level" = "2"
    "loa-max-age"         = tostring(var.level2_max_age_seconds)
  }
}

resource "keycloak_authentication_execution" "otp" {
  realm_id          = var.realm_id
  parent_flow_alias = keycloak_authentication_subflow.level2.alias
  authenticator     = "auth-otp-form"
  requirement       = "REQUIRED"
  depends_on        = [keycloak_authentication_execution.level2_condition]
}
