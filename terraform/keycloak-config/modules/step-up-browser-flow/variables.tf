variable "realm_id" { type = string }

variable "alias" {
  description = "Flow alias. To change a bound flow: create the new alias, re-bind, apply, THEN delete the old one."
  type        = string
  default     = "browser-step-up"
}

variable "level1_max_age_seconds" {
  description = "How long a password login satisfies level 1 (should match SSO max lifespan)."
  type        = number
  default     = 36000
}

variable "level2_max_age_seconds" {
  description = "How long an OTP satisfies level 2 before the user must step up again."
  type        = number
  default     = 300
}
