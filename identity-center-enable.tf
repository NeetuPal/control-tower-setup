# Enable and Configure IAM Identity Center (AWS SSO)

# Data source to get the Identity Center instance (must be enabled manually first)
data "aws_ssoadmin_instances" "main" {
  count = var.enable_identity_center ? 1 : 0
}

# Local values for Identity Center
locals {
  identity_center_enabled = var.enable_identity_center && length(data.aws_ssoadmin_instances.main) > 0
  identity_store_id       = local.identity_center_enabled ? tolist(data.aws_ssoadmin_instances.main[0].identity_store_ids)[0] : null
  sso_instance_arn        = local.identity_center_enabled ? tolist(data.aws_ssoadmin_instances.main[0].arns)[0] : null
}

# Create Identity Center Users
resource "aws_identitystore_user" "users" {
  for_each          = local.identity_center_enabled ? var.sso_users : {}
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

}

# Create Identity Center Groups
resource "aws_identitystore_group" "groups" {
  for_each          = local.identity_center_enabled ? var.sso_groups : {}
  identity_store_id = local.identity_store_id
  display_name      = each.key
  description       = each.value.description

}

# Create Group Memberships
resource "aws_identitystore_group_membership" "memberships" {
  for_each = local.identity_center_enabled ? {
    for membership in local.group_memberships : "${membership.group}-${membership.user}" => membership
  } : {}

  identity_store_id = local.identity_store_id
  group_id          = aws_identitystore_group.groups[each.value.group].group_id
  member_id         = aws_identitystore_user.users[each.value.user].user_id
}

# Local to flatten group memberships
locals {
  group_memberships = local.identity_center_enabled ? flatten([
    for group_name, group_config in var.sso_groups : [
      for user in group_config.members : {
        group = group_name
        user  = user
      }
    ]
  ]) : []
}

# Create Permission Sets
resource "aws_ssoadmin_permission_set" "permission_sets" {
  for_each         = local.identity_center_enabled ? var.sso_permission_sets : {}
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
      Type        = "Permission-Set"
    },
    var.additional_tags
  )
}

# Attach AWS Managed Policies to Permission Sets
resource "aws_ssoadmin_managed_policy_attachment" "managed_policies" {
  for_each = local.identity_center_enabled ? {
    for attachment in local.managed_policy_attachments : "${attachment.permission_set}-${attachment.policy_arn}" => attachment
  } : {}

  instance_arn       = local.sso_instance_arn
  managed_policy_arn = each.value.policy_arn
  permission_set_arn = aws_ssoadmin_permission_set.permission_sets[each.value.permission_set].arn
}

# Local to flatten managed policy attachments
locals {
  managed_policy_attachments = local.identity_center_enabled ? flatten([
    for ps_name, ps_config in var.sso_permission_sets : [
      for policy_arn in ps_config.managed_policies : {
        permission_set = ps_name
        policy_arn     = policy_arn
      }
    ]
  ]) : []
}

# Create Account Assignments
resource "aws_ssoadmin_account_assignment" "assignments" {
  for_each = local.identity_center_enabled ? {
    for assignment in local.account_assignments : "${assignment.account_id}-${assignment.permission_set}-${assignment.principal_type}-${assignment.principal_id}" => assignment
  } : {}

  instance_arn       = local.sso_instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.permission_sets[each.value.permission_set].arn

  principal_id   = each.value.principal_id
  principal_type = each.value.principal_type
  target_id      = each.value.account_id
  target_type    = "AWS_ACCOUNT"
}

# Local to flatten account assignments
locals {
  account_assignments = local.identity_center_enabled ? flatten([
    for assignment in var.sso_account_assignments : [
      for principal in assignment.principals : {
        account_id      = assignment.account_id
        permission_set  = assignment.permission_set
        principal_type  = principal.type
        principal_id    = principal.type == "USER" ? aws_identitystore_user.users[principal.name].user_id : aws_identitystore_group.groups[principal.name].group_id
      }
    ]
  ]) : []
}

# External Identity Provider (SAML)
resource "aws_ssoadmin_trusted_token_issuer" "external_providers" {
  for_each = local.identity_center_enabled ? var.trusted_token_issuers : {}

  instance_arn                  = local.sso_instance_arn
  name                         = each.value.name
  trusted_token_issuer_type    = each.value.trusted_token_issuer_type
  trusted_token_issuer_configuration {
    oidc_jwt_configuration {
      issuer_url                     = each.value.issuer_url
      claim_attribute_path           = each.value.claim_attribute_path
      identity_store_attribute_path  = each.value.identity_store_attribute_path
      jwks_retrieval_option          = each.value.jwks_retrieval_option
    }
  }

  tags = merge(
    {
      Name        = each.value.name
      Environment = var.environment
      Type        = "Token-Issuer"
    },
    var.additional_tags
  )
}