# IAM Identity Center Variables

variable "enable_identity_center" {
  description = "Enable IAM Identity Center (AWS SSO) configuration"
  type        = bool
  default     = false
}

# SSO Users Configuration
variable "sso_users" {
  description = "Map of SSO users to create"
  type = map(object({
    display_name = string
    given_name   = string
    family_name  = string
    email        = string
    phone_number = optional(string)
    address = optional(object({
      country        = string
      city           = string
      postal_code    = string
      region         = string
      street_address = string
    }))
  }))
  default = {}
}

# SSO Groups Configuration
variable "sso_groups" {
  description = "Map of SSO groups to create"
  type = map(object({
    description = string
    members     = list(string)
    external_id = optional(string)
  }))
  default = {}
}

# Permission Sets Configuration
variable "sso_permission_sets" {
  description = "Map of permission sets to create"
  type = map(object({
    description      = string
    session_duration = optional(string, "PT8H")
    managed_policies = optional(list(string), [])
    customer_managed_policies = optional(list(object({
      name = string
      path = optional(string, "/")
    })), [])
    inline_policy = optional(string)
  }))
  default = {}
}

# Account Assignments Configuration
variable "sso_account_assignments" {
  description = "List of account assignments for permission sets"
  type = list(object({
    account_id     = string
    permission_set = string
    principals = list(object({
      type = string # USER or GROUP
      name = string
    }))
  }))
  default = []
}

# Applications Configuration
variable "sso_applications" {
  description = "Map of SSO applications to create"
  type = map(object({
    provider_arn     = string
    description      = string
    client_token     = optional(string)
    portal_options   = optional(map(string))
    status           = optional(string, "ENABLED")
    assignments = optional(list(object({
      type = string # USER or GROUP
      name = string
    })), [])
  }))
  default = {}
}

# Identity Provider Configuration
variable "external_identity_providers" {
  description = "Configuration for external identity providers"
  type = map(object({
    provider_type = string # SAML or OIDC
    provider_name = string
    metadata_url  = optional(string)
    metadata_file = optional(string)
    attribute_mapping = optional(map(string), {
      "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/emailaddress" = "${path:enterprise.email}"
      "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/name"         = "${path:enterprise.displayName}"
    })
  }))
  default = {}
}

# Trusted Token Issuer Configuration
variable "trusted_token_issuers" {
  description = "Configuration for trusted token issuers"
  type = map(object({
    issuer_url                = string
    client_assertion_audience = optional(string)
    name                      = string
    trusted_token_issuer_type = string
  }))
  default = {}
}