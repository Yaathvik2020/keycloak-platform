variable "realm_id" { type = string }
variable "client_id" { type = string }

variable "name" {
  type    = string
  default = null
}

variable "description" {
  type    = string
  default = "Managed by Terraform"
}

variable "access_type" {
  description = "PUBLIC (SPA/mobile, no secret) or CONFIDENTIAL (server-side, has secret)"
  type        = string
  validation {
    condition     = contains(["PUBLIC", "CONFIDENTIAL"], var.access_type)
    error_message = "access_type must be PUBLIC or CONFIDENTIAL."
  }
}

variable "standard_flow_enabled" {
  description = "Authorization code flow (redirect client). false for pure APIs / machine clients."
  type        = bool
  default     = true
}

variable "pkce_method" {
  type    = string
  default = "S256"
  validation {
    condition     = contains(["S256", ""], var.pkce_method)
    error_message = "Only S256 (or empty for confidential legacy clients) is allowed; 'plain' is insecure."
  }
}

variable "allow_ropc" {
  description = "Resource Owner Password Credentials. DEPRECATED (OAuth 2.1). Only for clients mid-migration."
  type        = bool
  default     = false
}

variable "ropc_sunset_date" {
  description = "Mandatory when allow_ropc = true. Recorded on the client as an attribute."
  type        = string
  default     = ""
}

variable "service_accounts_enabled" {
  description = "client_credentials grant (machine-to-machine)"
  type        = bool
  default     = false
}

variable "valid_redirect_uris" {
  type    = list(string)
  default = []
}

variable "valid_post_logout_redirect_uris" {
  type    = list(string)
  default = []
}

variable "web_origins" {
  description = "CORS origins. '+' = derive from redirect URIs."
  type        = list(string)
  default     = ["+"]
}

variable "access_token_lifespan" {
  description = "Override realm default, e.g. \"2m\". Empty = realm default."
  type        = string
  default     = ""
}

variable "client_session_idle_timeout" {
  type    = string
  default = ""
}

variable "client_session_max_lifespan" {
  type    = string
  default = ""
}

variable "minimum_acr" {
  description = "Force a minimum level for every login to this client, e.g. \"gold\" = always MFA."
  type        = string
  default     = ""
}

variable "default_acr_values" {
  type    = list(string)
  default = []
}

variable "audiences" {
  description = "Client IDs of APIs to add to this client's access token 'aud' claim."
  type        = list(string)
  default     = []
}
