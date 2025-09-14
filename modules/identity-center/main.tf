# IAM Identity Center (AWS SSO) Configuration

# Data source to get the Identity Center instance
data "aws_ssoadmin_instances" "main" {}

locals {
  identity_store_id = tolist(data.aws_ssoadmin_instances.main.identity_store_ids)[0]
  sso_instance_arn  = tolist(data.aws_ssoadmin_instances.main.arns)[0]
}

# Create Identity Center Groups
resource "aws_identitystore_group" "groups" {
  for_each          = var.sso_groups
  identity_store_id = local.identity_store_id
  display_name      = each.key
  description       = each.value.description

  dynamic "external_ids" {
    for_each = each.value.external_id != null ? [each.value.external_id] : []
    content {
      id     = external_ids.value
      issuer = "ExternalDirectory"
    }
  }
}

# Create Identity Center Users
resource "aws_identitystore_user" "users" {
  for_each          = var.sso_users
  identity_store_id = local.identity_store_id
  user_name         = each.key
  display_name      = each.value.display_name

  name {
    given_name  = each.value.given_name
    family_name = each.value.family_name
  }

  emails {
    value   = each.value.email
    primary = true
    type    = "work"
  }

  dynamic "phone_numbers" {
    for_each = each.value.phone_number != null ? [each.value.phone_number] : []
    content {
      value   = phone_numbers.value
      primary = true
      type    = "work"
    }
  }

  dynamic "addresses" {
    for_each = each.value.address != null ? [each.value.address] : []
    content {
      country        = addresses.value.country
      locality       = addresses.value.city
      postal_code    = addresses.value.postal_code
      region         = addresses.value.region
      street_address = addresses.value.street_address
      type           = "work"
      primary        = true
    }
  }
}

# Create Group Memberships
resource "aws_identitystore_group_membership" "memberships" {
  for_each = {
    for membership in local.group_memberships : "${membership.group}-${membership.user}" => membership
  }

  identity_store_id = local.identity_store_id
  group_id          = aws_identitystore_group.groups[each.value.group].group_id
  member_id         = aws_identitystore_user.users[each.value.user].user_id
}

# Local to flatten group memberships
locals {
  group_memberships = flatten([
    for group_name, group_config in var.sso_groups : [
      for user in group_config.members : {
        group = group_name
        user  = user
      }
    ]
  ])
}

# Create Permission Sets
resource "aws_ssoadmin_permission_set" "permission_sets" {
  for_each         = var.sso_permission_sets
  instance_arn     = local.sso_instance_arn
  name             = each.key
  description      = each.value.description
  session_duration = each.value.session_duration

  dynamic "inline_policy" {
    for_each = each.value.inline_policy != null ? [each.value.inline_policy] : []
    content {
      inline_policy = inline_policy.value
    }
  }

  tags = merge(
    {
      Name        = each.key
      Environment = var.environment
    },
    var.additional_tags
  )
}

# Attach AWS Managed Policies to Permission Sets
resource "aws_ssoadmin_managed_policy_attachment" "managed_policies" {
  for_each = {
    for attachment in local.managed_policy_attachments : "${attachment.permission_set}-${attachment.policy_arn}" => attachment
  }

  instance_arn       = local.sso_instance_arn
  managed_policy_arn = each.value.policy_arn
  permission_set_arn = aws_ssoadmin_permission_set.permission_sets[each.value.permission_set].arn
}

# Local to flatten managed policy attachments
locals {
  managed_policy_attachments = flatten([
    for ps_name, ps_config in var.sso_permission_sets : [
      for policy_arn in ps_config.managed_policies : {
        permission_set = ps_name
        policy_arn     = policy_arn
      }
    ]
  ])
}

# Create Customer Managed Policy Attachments
resource "aws_ssoadmin_customer_managed_policy_attachment" "customer_policies" {
  for_each = {
    for attachment in local.customer_policy_attachments : "${attachment.permission_set}-${attachment.policy_name}" => attachment
  }

  instance_arn       = local.sso_instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.permission_sets[each.value.permission_set].arn

  customer_managed_policy_reference {
    name = each.value.policy_name
    path = each.value.policy_path
  }
}

# Local to flatten customer managed policy attachments
locals {
  customer_policy_attachments = flatten([
    for ps_name, ps_config in var.sso_permission_sets : [
      for policy in ps_config.customer_managed_policies : {
        permission_set = ps_name
        policy_name    = policy.name
        policy_path    = policy.path
      }
    ]
  ])
}

# Create Account Assignments
resource "aws_ssoadmin_account_assignment" "assignments" {
  for_each = {
    for assignment in local.account_assignments : "${assignment.account_id}-${assignment.permission_set}-${assignment.principal_type}-${assignment.principal_id}" => assignment
  }

  instance_arn       = local.sso_instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.permission_sets[each.value.permission_set].arn

  principal_id   = each.value.principal_id
  principal_type = each.value.principal_type
  target_id      = each.value.account_id
  target_type    = "AWS_ACCOUNT"
}

# Local to flatten account assignments
locals {
  account_assignments = flatten([
    for assignment in var.sso_account_assignments : [
      for principal in assignment.principals : {
        account_id      = assignment.account_id
        permission_set  = assignment.permission_set
        principal_type  = principal.type
        principal_id    = principal.type == "USER" ? aws_identitystore_user.users[principal.name].user_id : aws_identitystore_group.groups[principal.name].group_id
      }
    ]
  ])
}

# Application Assignment (for SAML/OIDC applications)
resource "aws_ssoadmin_application" "applications" {
  for_each                     = var.sso_applications
  application_provider_arn     = each.value.provider_arn
  instance_arn                 = local.sso_instance_arn
  name                         = each.key
  description                  = each.value.description
  client_token                 = each.value.client_token
  portal_options               = each.value.portal_options
  status                       = each.value.status

  tags = merge(
    {
      Name        = each.key
      Environment = var.environment
    },
    var.additional_tags
  )
}

# Application Assignment to Users/Groups
resource "aws_ssoadmin_application_assignment" "app_assignments" {
  for_each = {
    for assignment in local.application_assignments : "${assignment.application}-${assignment.principal_type}-${assignment.principal_id}" => assignment
  }

  application_arn = aws_ssoadmin_application.applications[each.value.application].application_arn
  principal_id    = each.value.principal_id
  principal_type  = each.value.principal_type
}

# Local to flatten application assignments
locals {
  application_assignments = flatten([
    for app_name, app_config in var.sso_applications : [
      for principal in app_config.assignments : {
        application    = app_name
        principal_type = principal.type
        principal_id   = principal.type == "USER" ? aws_identitystore_user.users[principal.name].user_id : aws_identitystore_group.groups[principal.name].group_id
      }
    ]
  ])
}