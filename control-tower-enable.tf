# AWS Control Tower Configuration

# Data source to check if Control Tower is already enabled
data "aws_organizations_organization" "main" {
  count = var.enable_control_tower ? 1 : 0
}

# Control Tower Landing Zone
resource "aws_controltower_landing_zone" "main" {
  count   = var.enable_control_tower ? 1 : 0
  version = var.control_tower_version

  manifest_json = jsonencode({
    governedRegions = var.control_tower_governed_regions
    organizationStructure = {
      security = {
        name = var.control_tower_security_ou_name
      }
      sandbox = {
        name = var.control_tower_sandbox_ou_name
      }
    }
    centralizedLogging = {
      accountId = var.control_tower_log_archive_account_id != "" ? var.control_tower_log_archive_account_id : null
      configurations = {
        loggingBucket = {
          retentionConfiguration = {
            retentionPeriod = var.control_tower_log_retention_days
          }
        }
        accessLoggingBucket = {
          retentionConfiguration = {
            retentionPeriod = var.control_tower_access_log_retention_days
          }
        }
        kmsKeyId = var.control_tower_kms_key_id != "" ? var.control_tower_kms_key_id : null
      }
    }
    securityRoles = {
      accountId = var.control_tower_audit_account_id != "" ? var.control_tower_audit_account_id : null
    }
    accessManagement = {
      enabled = var.control_tower_access_management_enabled
    }
  })

  tags = merge(
    {
      Name        = "${var.project_name}-control-tower"
      Environment = var.environment
      ManagedBy   = "terraform"
    },
    var.additional_tags
  )
}

# Control Tower Controls (Guardrails)
resource "aws_controltower_control" "controls" {
  for_each = var.enable_control_tower ? var.control_tower_controls : {}

  control_identifier = each.value.control_identifier
  target_identifier  = each.value.target_identifier

  dynamic "parameters" {
    for_each = each.value.parameters != null ? [each.value.parameters] : []
    content {
      key   = parameters.value.key
      value = parameters.value.value
    }
  }

  depends_on = [aws_controltower_landing_zone.main]
}

# Account Factory for Control Tower
resource "aws_controltower_account" "accounts" {
  for_each = var.enable_control_tower ? var.control_tower_accounts : {}

  name  = each.value.name
  email = each.value.email

  parent_organizational_unit = each.value.organizational_unit
  
  dynamic "path_id" {
    for_each = each.value.path_id != null ? [each.value.path_id] : []
    content {
      path_id = path_id.value
    }
  }

  tags = merge(
    {
      Name        = each.value.name
      Environment = var.environment
      AccountType = each.value.account_type
      ManagedBy   = "terraform"
    },
    var.additional_tags,
    each.value.additional_tags
  )

  depends_on = [aws_controltower_landing_zone.main]
}

# Service Catalog Portfolio for Account Factory
data "aws_servicecatalog_portfolio" "account_factory" {
  count = var.enable_control_tower && var.control_tower_enable_account_factory ? 1 : 0

  accept_language = "en"
  id              = var.control_tower_account_factory_portfolio_id

  depends_on = [aws_controltower_landing_zone.main]
}

# Local values for Control Tower configuration
locals {
  control_tower_enabled = var.enable_control_tower && length(aws_controltower_landing_zone.main) > 0
  
  # Default guardrails that should be enabled
  default_controls = var.enable_control_tower ? {
    "aws-controltower_AWS-GR_AUDIT_BUCKET_PUBLIC_ACCESS_PROHIBITED" = {
      control_identifier = "arn:aws:controltower:${var.aws_region}::control/AWS-GR_AUDIT_BUCKET_PUBLIC_ACCESS_PROHIBITED"
      target_identifier  = "arn:aws:organizations::${data.aws_caller_identity.current[0].account_id}:ou/o-${data.aws_organizations_organization.main[0].id}/ou-root"
      parameters         = null
    }
    "aws-controltower_AWS-GR_CLOUDTRAIL_ENABLED" = {
      control_identifier = "arn:aws:controltower:${var.aws_region}::control/AWS-GR_CLOUDTRAIL_ENABLED"
      target_identifier  = "arn:aws:organizations::${data.aws_caller_identity.current[0].account_id}:ou/o-${data.aws_organizations_organization.main[0].id}/ou-root"
      parameters         = null
    }
    "aws-controltower_AWS-GR_EBS_OPTIMIZED_INSTANCE" = {
      control_identifier = "arn:aws:controltower:${var.aws_region}::control/AWS-GR_EBS_OPTIMIZED_INSTANCE"
      target_identifier  = "arn:aws:organizations::${data.aws_caller_identity.current[0].account_id}:ou/o-${data.aws_organizations_organization.main[0].id}/ou-root"
      parameters         = null
    }
  } : {}
}

# Data source for current AWS account
data "aws_caller_identity" "current" {
  count = var.enable_control_tower ? 1 : 0
}

# CloudFormation Stack for additional Control Tower configuration
resource "aws_cloudformation_stack" "control_tower_customizations" {
  count = var.enable_control_tower && var.control_tower_enable_customizations ? 1 : 0
  
  name = "${var.project_name}-control-tower-customizations"

  template_body = jsonencode({
    AWSTemplateFormatVersion = "2010-09-09"
    Description = "Control Tower Customizations"
    
    Resources = {
      ControlTowerCustomizationRole = {
        Type = "AWS::IAM::Role"
        Properties = {
          RoleName = "ControlTowerCustomizationRole"
          AssumeRolePolicyDocument = {
            Version = "2012-10-17"
            Statement = [
              {
                Effect = "Allow"
                Principal = {
                  Service = "controltower.amazonaws.com"
                }
                Action = "sts:AssumeRole"
              }
            ]
          }
          ManagedPolicyArns = [
            "arn:aws:iam::aws:policy/service-role/AWSControlTowerServiceRolePolicy"
          ]
        }
      }
    }
    
    Outputs = {
      CustomizationRoleArn = {
        Description = "ARN of the Control Tower Customization Role"
        Value = {
          "Fn::GetAtt" = ["ControlTowerCustomizationRole", "Arn"]
        }
      }
    }
  })

  capabilities = ["CAPABILITY_NAMED_IAM"]

  tags = merge(
    {
      Name        = "${var.project_name}-control-tower-customizations"
      Environment = var.environment
      ManagedBy   = "terraform"
    },
    var.additional_tags
  )

  depends_on = [aws_controltower_landing_zone.main]
}