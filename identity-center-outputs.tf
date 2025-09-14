# IAM Identity Center Outputs

output "identity_center_instance_arn" {
  description = "ARN of the Identity Center instance"
  value       = local.identity_center_enabled ? local.sso_instance_arn : null
}

output "identity_store_id" {
  description = "Identity Store ID"
  value       = local.identity_center_enabled ? local.identity_store_id : null
}

# User Outputs
output "sso_users" {
  description = "Map of created SSO users"
  value = local.identity_center_enabled ? {
    for k, v in aws_identitystore_user.users : k => {
      user_id      = v.user_id
      user_name    = v.user_name
      display_name = v.display_name
      email        = v.emails[0].value
    }
  } : {}
}

# Group Outputs
output "sso_groups" {
  description = "Map of created SSO groups"
  value = local.identity_center_enabled ? {
    for k, v in aws_identitystore_group.groups : k => {
      group_id     = v.group_id
      display_name = v.display_name
      description  = v.description
    }
  } : {}
}

# Permission Set Outputs
output "sso_permission_sets" {
  description = "Map of created permission sets"
  value = local.identity_center_enabled ? {
    for k, v in aws_ssoadmin_permission_set.permission_sets : k => {
      arn              = v.arn
      name             = v.name
      description      = v.description
      session_duration = v.session_duration
    }
  } : {}
}

# SSO Portal URL
output "sso_portal_url" {
  description = "AWS SSO Portal URL"
  value       = local.identity_center_enabled ? "https://${split("/", local.sso_instance_arn)[1]}.awsapps.com/start" : null
}

# Account Assignment Summary
output "account_assignments_summary" {
  description = "Summary of account assignments"
  value = local.identity_center_enabled ? [
    for assignment in var.sso_account_assignments : {
      account_id     = assignment.account_id
      permission_set = assignment.permission_set
      principals     = assignment.principals
    }
  ] : []
}

# Login Instructions
output "sso_login_instructions" {
  description = "Instructions for SSO login"
  value = local.identity_center_enabled ? {
    portal_url = "https://${split("/", local.sso_instance_arn)[1]}.awsapps.com/start"
    cli_login  = "aws sso login --profile <profile-name>"
    configure_profile = "aws configure sso"
  } : null
}