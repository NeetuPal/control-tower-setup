# AWS Control Tower Variables

variable "enable_control_tower" {
  description = "Enable AWS Control Tower configuration"
  type        = bool
  default     = false
}

variable "control_tower_version" {
  description = "Version of Control Tower Landing Zone"
  type        = string
  default     = "3.3"
}

variable "control_tower_governed_regions" {
  description = "List of AWS regions to be governed by Control Tower"
  type        = list(string)
  default     = ["us-east-1", "us-west-2"]
}

variable "control_tower_security_ou_name" {
  description = "Name of the Security Organizational Unit"
  type        = string
  default     = "Security"
}

variable "control_tower_sandbox_ou_name" {
  description = "Name of the Sandbox Organizational Unit"
  type        = string
  default     = "Sandbox"
}

variable "control_tower_log_archive_account_id" {
  description = "Account ID for the Log Archive account (leave empty for auto-creation)"
  type        = string
  default     = ""
}

variable "control_tower_audit_account_id" {
  description = "Account ID for the Audit account (leave empty for auto-creation)"
  type        = string
  default     = ""
}

variable "control_tower_log_retention_days" {
  description = "Number of days to retain logs in the logging bucket"
  type        = number
  default     = 365
}

variable "control_tower_access_log_retention_days" {
  description = "Number of days to retain access logs"
  type        = number
  default     = 3653
}

variable "control_tower_kms_key_id" {
  description = "KMS Key ID for encrypting Control Tower logs (leave empty for default)"
  type        = string
  default     = ""
}

variable "control_tower_access_management_enabled" {
  description = "Enable AWS SSO integration with Control Tower"
  type        = bool
  default     = true
}

variable "control_tower_enable_account_factory" {
  description = "Enable Account Factory for automated account provisioning"
  type        = bool
  default     = true
}

variable "control_tower_enable_customizations" {
  description = "Enable Control Tower customizations"
  type        = bool
  default     = false
}

# Control Tower Controls (Guardrails)
variable "control_tower_controls" {
  description = "Map of Control Tower controls (guardrails) to enable"
  type = map(object({
    control_identifier = string
    target_identifier  = string
    parameters = optional(object({
      key   = string
      value = string
    }))
  }))
  default = {}
}

# Account Factory Configuration
variable "control_tower_accounts" {
  description = "Map of accounts to create through Control Tower Account Factory"
  type = map(object({
    name                = string
    email               = string
    organizational_unit = string
    account_type        = optional(string, "member")
    path_id            = optional(string)
    additional_tags    = optional(map(string), {})
  }))
  default = {}
}

# Organizational Units Configuration
variable "control_tower_organizational_units" {
  description = "Additional Organizational Units to create"
  type = map(object({
    name        = string
    parent_id   = optional(string)
    description = optional(string)
  }))
  default = {}
}

# Service Control Policies
variable "control_tower_service_control_policies" {
  description = "Service Control Policies to attach to OUs"
  type = map(object({
    name        = string
    description = string
    policy      = string
    targets     = list(string)
  }))
  default = {}
}

# Customizations for Control Tower (CfCT)
variable "control_tower_customizations_config" {
  description = "Configuration for Control Tower Customizations"
  type = object({
    enable_cfct                = optional(bool, false)
    cfct_template_bucket      = optional(string, "")
    cfct_configuration_bucket = optional(string, "")
    cfct_pipeline_source      = optional(string, "codecommit")
    cfct_repository_name      = optional(string, "")
  })
  default = {}
}

# Compliance and Monitoring
variable "control_tower_compliance_config" {
  description = "Compliance and monitoring configuration"
  type = object({
    enable_config_rules           = optional(bool, true)
    enable_cloudtrail_insights   = optional(bool, false)
    enable_security_hub          = optional(bool, true)
    enable_guardduty             = optional(bool, true)
    enable_macie                 = optional(bool, false)
    notification_email           = optional(string, "")
  })
  default = {}
}

# Cost Management
variable "control_tower_cost_management" {
  description = "Cost management configuration for Control Tower"
  type = object({
    enable_cost_anomaly_detection = optional(bool, true)
    enable_budgets               = optional(bool, true)
    monthly_budget_limit         = optional(number, 1000)
    budget_notification_email    = optional(string, "")
  })
  default = {}
}