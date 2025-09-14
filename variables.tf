# AWS Provider Configuration Variables
variable "aws_region" {
  description = "AWS region where resources will be created"
  type        = string
  default     = "us-west-2"
}

variable "aws_access_key" {
  description = "AWS access key ID"
  type        = string
  sensitive   = true
}

variable "aws_secret_key" {
  description = "AWS secret access key"
  type        = string
  sensitive   = true
  default     = ""
}

# AWS Secrets Manager and Parameter Store Configuration
variable "use_secrets_manager" {
  description = "Whether to retrieve credentials from AWS Secrets Manager and Parameter Store"
  type        = bool
  default     = false
}

variable "aws_credentials_secret_name" {
  description = "Name of the secret in AWS Secrets Manager containing AWS credentials"
  type        = string
  default     = ""
}

variable "aws_access_key_parameter" {
  description = "Parameter Store path for AWS access key ID (alternative to storing in Secrets Manager)"
  type        = string
  default     = ""
}

variable "pem_file_secret_name" {
  description = "Name of the secret in AWS Secrets Manager containing the PEM file content"
  type        = string
  default     = ""
}

variable "secrets_manager_region" {
  description = "AWS region where secrets are stored (if different from deployment region)"
  type        = string
  default     = ""
}

# EC2 Instance Variables
variable "ami_id" {
  description = "AMI ID for the EC2 instance"
  type        = string
  default     = "ami-0c02fb55956c7d316" # Amazon Linux 2 AMI (HVM) - Kernel 5.10, SSD Volume Type
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t2.micro"
}

variable "key_pair_name" {
  description = "Name of the AWS key pair for SSH access"
  type        = string
}

# Storage Configuration
variable "root_volume_size" {
  description = "Size of the root EBS volume in GB"
  type        = number
  default     = 20
}

variable "root_volume_type" {
  description = "Type of the root EBS volume"
  type        = string
  default     = "gp3"
}

variable "root_volume_encrypted" {
  description = "Whether to encrypt the root EBS volume"
  type        = bool
  default     = true
}

# Network Configuration
variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for public subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "availability_zone" {
  description = "Availability zone for the subnet"
  type        = string
  default     = ""
}

# Security Group and Port Configuration
variable "allowed_ports" {
  description = "List of ports to allow inbound traffic"
  type        = list(object({
    port        = number
    protocol    = string
    cidr_blocks = list(string)
    description = string
  }))
  default = [
    {
      port        = 22
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
      description = "SSH access"
    },
    {
      port        = 80
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
      description = "HTTP access"
    },
    {
      port        = 443
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
      description = "HTTPS access"
    }
  ]
}

# Tagging
variable "project_name" {
  description = "Name of the project for resource tagging"
  type        = string
  default     = "terraform-ec2-project"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "additional_tags" {
  description = "Additional tags to apply to resources"
  type        = map(string)
  default     = {}
}

# IAM Configuration
variable "create_iam_role" {
  description = "Whether to create a new IAM role for the EC2 instance"
  type        = bool
  default     = false
}

variable "iam_role_name" {
  description = "Name of the IAM role to create or attach to the EC2 instance"
  type        = string
  default     = ""
}

variable "existing_iam_role_name" {
  description = "Name of an existing IAM role to attach to the EC2 instance (used when create_iam_role is false)"
  type        = string
  default     = ""
}

variable "iam_policies" {
  description = "List of IAM policy ARNs to attach to the IAM role"
  type        = list(string)
  default     = []
}

variable "custom_iam_policy" {
  description = "Custom IAM policy document in JSON format"
  type        = string
  default     = ""
}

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
  }))
  default = {}
}

# SSO Groups Configuration
variable "sso_groups" {
  description = "Map of SSO groups to create"
  type = map(object({
    description = string
    members     = list(string)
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
    inline_policy    = optional(string)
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

# External Identity Providers
variable "external_identity_providers" {
  description = "Configuration for external identity providers"
  type = map(object({
    provider_type = string # SAML or OIDC
    provider_name = string
    metadata_url  = optional(string)
    metadata_file = optional(string)
    attribute_mapping = optional(map(string), {
      "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/emailaddress" = "$${path:enterprise.email}"
      "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/name"         = "$${path:enterprise.displayName}"
    })
  }))
  default = {}
}

# Trusted Token Issuers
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
# (Add your variable declarations here)

variable "control_tower_account_factory_portfolio_id" {
  description = "The Service Catalog Portfolio ID for the Control Tower Account Factory"
  type        = string
  default     = ""
}