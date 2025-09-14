# AWS Control Tower Outputs

output "control_tower_landing_zone_arn" {
  description = "ARN of the Control Tower Landing Zone"
  value       = var.enable_control_tower && length(aws_controltower_landing_zone.main) > 0 ? aws_controltower_landing_zone.main[0].arn : null
}

output "control_tower_landing_zone_version" {
  description = "Version of the Control Tower Landing Zone"
  value       = var.enable_control_tower && length(aws_controltower_landing_zone.main) > 0 ? aws_controltower_landing_zone.main[0].latest_available_version : null
}

output "control_tower_home_region" {
  description = "Home region for Control Tower"
  value       = var.enable_control_tower ? var.aws_region : null
}

output "control_tower_governed_regions" {
  description = "List of regions governed by Control Tower"
  value       = var.enable_control_tower ? var.control_tower_governed_regions : []
}

# Organization Information
output "organization_id" {
  description = "AWS Organizations ID"
  value       = var.enable_control_tower && length(data.aws_organizations_organization.main) > 0 ? data.aws_organizations_organization.main[0].id : null
}

output "organization_arn" {
  description = "AWS Organizations ARN"
  value       = var.enable_control_tower && length(data.aws_organizations_organization.main) > 0 ? data.aws_organizations_organization.main[0].arn : null
}

output "organization_master_account_id" {
  description = "AWS Organizations master account ID"
  value       = var.enable_control_tower && length(data.aws_organizations_organization.main) > 0 ? data.aws_organizations_organization.main[0].master_account_id : null
}

# Control Tower Accounts
output "control_tower_accounts" {
  description = "Map of Control Tower managed accounts"
  value = var.enable_control_tower ? {
    for k, v in aws_controltower_account.accounts : k => {
      id                     = v.id
      name                   = v.name
      email                  = v.email
      organizational_unit    = v.parent_organizational_unit
      enrollment_status      = v.enrollment_status
    }
  } : {}
}

# Control Tower Controls
output "control_tower_controls" {
  description = "Map of enabled Control Tower controls"
  value = var.enable_control_tower ? {
    for k, v in aws_controltower_control.controls : k => {
      control_identifier = v.control_identifier
      target_identifier  = v.target_identifier
      arn               = v.arn
    }
  } : {}
}

# Service Catalog Information
output "account_factory_portfolio_id" {
  description = "Service Catalog Portfolio ID for Account Factory"
  value       = var.enable_control_tower && var.control_tower_enable_account_factory && length(data.aws_servicecatalog_portfolio.account_factory) > 0 ? data.aws_servicecatalog_portfolio.account_factory[0].id : null
}

# Control Tower Dashboard URL
output "control_tower_dashboard_url" {
  description = "URL to the Control Tower dashboard"
  value       = var.enable_control_tower ? "https://${var.aws_region}.console.aws.amazon.com/controltower/home/dashboard" : null
}

# Account Factory URL
output "account_factory_url" {
  description = "URL to the Account Factory"
  value       = var.enable_control_tower ? "https://${var.aws_region}.console.aws.amazon.com/controltower/home/accountfactory" : null
}

# Organizations Console URL
output "organizations_console_url" {
  description = "URL to the AWS Organizations console"
  value       = var.enable_control_tower ? "https://console.aws.amazon.com/organizations/v2/home/dashboard" : null
}

# Control Tower Setup Status
output "control_tower_setup_status" {
  description = "Status information for Control Tower setup"
  value = var.enable_control_tower ? {
    landing_zone_enabled    = length(aws_controltower_landing_zone.main) > 0
    controls_enabled       = length(aws_controltower_control.controls)
    accounts_managed       = length(aws_controltower_account.accounts)
    customizations_enabled = var.control_tower_enable_customizations
    account_factory_enabled = var.control_tower_enable_account_factory
  } : null
}

# Cost Information
output "control_tower_cost_estimate" {
  description = "Estimated monthly costs for Control Tower"
  value = var.enable_control_tower ? {
    base_cost_per_account = "~$3.00 per account per month"
    data_events_cost     = "~$0.10 per 100,000 events"
    config_rules_cost    = "~$0.003 per configuration item"
    cloudtrail_cost      = "~$2.00 per 100,000 events"
    note                = "Actual costs depend on usage and number of accounts"
  } : null
}

# Next Steps
output "control_tower_next_steps" {
  description = "Next steps after Control Tower deployment"
  value = var.enable_control_tower ? [
    "1. Review the Control Tower dashboard for setup status",
    "2. Configure additional guardrails as needed",
    "3. Set up Account Factory for automated account provisioning",
    "4. Configure AWS SSO for centralized access management",
    "5. Review and customize organizational units structure",
    "6. Set up monitoring and alerting for compliance",
    "7. Configure cost management and budgets"
  ] : []
}