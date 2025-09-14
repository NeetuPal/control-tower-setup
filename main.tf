# Configure the AWS Provider
terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Data sources for retrieving secrets and parameters
data "aws_secretsmanager_secret" "aws_credentials" {
  count = var.use_secrets_manager && var.aws_credentials_secret_name != "" ? 1 : 0
  name  = var.aws_credentials_secret_name
}

data "aws_secretsmanager_secret_version" "aws_credentials" {
  count     = var.use_secrets_manager && var.aws_credentials_secret_name != "" ? 1 : 0
  secret_id = data.aws_secretsmanager_secret.aws_credentials[0].id
}

data "aws_ssm_parameter" "aws_access_key" {
  count = var.use_secrets_manager && var.aws_access_key_parameter != "" ? 1 : 0
  name  = var.aws_access_key_parameter
}

data "aws_secretsmanager_secret" "pem_file" {
  count = var.use_secrets_manager && var.pem_file_secret_name != "" ? 1 : 0
  name  = var.pem_file_secret_name
}

data "aws_secretsmanager_secret_version" "pem_file" {
  count     = var.use_secrets_manager && var.pem_file_secret_name != "" ? 1 : 0
  secret_id = data.aws_secretsmanager_secret.pem_file[0].id
}

# Local values for handling credentials
locals {
  # Parse secret key from Secrets Manager if enabled
  aws_credentials = var.use_secrets_manager && var.aws_credentials_secret_name != "" ? jsondecode(data.aws_secretsmanager_secret_version.aws_credentials[0].secret_string) : {}
  
  # Determine which credentials to use
  aws_access_key = var.use_secrets_manager ? (
    var.aws_access_key_parameter != "" ? data.aws_ssm_parameter.aws_access_key[0].value : 
    var.aws_credentials_secret_name != "" ? local.aws_credentials.access_key :
    var.aws_access_key
  ) : var.aws_access_key
  
  # Secret key always comes from Secrets Manager when use_secrets_manager is true
  aws_secret_key = var.use_secrets_manager && var.aws_credentials_secret_name != "" ? local.aws_credentials.secret_key : var.aws_secret_key
  
  # PEM file content
  pem_file_content = var.use_secrets_manager && var.pem_file_secret_name != "" ? data.aws_secretsmanager_secret_version.pem_file[0].secret_string : ""
}

provider "aws" {
  region     = var.aws_region
  access_key = local.aws_access_key
  secret_key = local.aws_secret_key
}

# Data source for availability zones
data "aws_availability_zones" "available" {
  state = "available"
}

# Create VPC
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    {
      Name        = "${var.project_name}-vpc"
      Environment = var.environment
    },
    var.additional_tags
  )
}

# Create Internet Gateway
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    {
      Name        = "${var.project_name}-igw"
      Environment = var.environment
    },
    var.additional_tags
  )
}

# Create public subnet
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = var.availability_zone != "" ? var.availability_zone : data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = merge(
    {
      Name        = "${var.project_name}-public-subnet"
      Environment = var.environment
      Type        = "Public"
    },
    var.additional_tags
  )
}

# Create route table for public subnet
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(
    {
      Name        = "${var.project_name}-public-rt"
      Environment = var.environment
    },
    var.additional_tags
  )
}

# Associate route table with public subnet
resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Create security group
resource "aws_security_group" "ec2_sg" {
  name        = "${var.project_name}-ec2-sg"
  description = "Security group for EC2 instance"
  vpc_id      = aws_vpc.main.id

  # Dynamic ingress rules based on allowed_ports variable
  dynamic "ingress" {
    for_each = var.allowed_ports
    content {
      from_port   = ingress.value.port
      to_port     = ingress.value.port
      protocol    = ingress.value.protocol
      cidr_blocks = ingress.value.cidr_blocks
      description = ingress.value.description
    }
  }

  # Outbound rules (allow all outbound traffic)
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "All outbound traffic"
  }

  tags = merge(
    {
      Name        = "${var.project_name}-ec2-sg"
      Environment = var.environment
    },
    var.additional_tags
  )
}

# Create EC2 instance
resource "aws_instance" "main" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  key_name              = var.key_pair_name
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]
  subnet_id             = aws_subnet.public.id
  iam_instance_profile   = var.create_iam_role || var.existing_iam_role_name != "" ? aws_iam_instance_profile.ec2_profile[0].name : null

  root_block_device {
    volume_type = var.root_volume_type
    volume_size = var.root_volume_size
    encrypted   = var.root_volume_encrypted
    
    tags = merge(
      {
        Name        = "${var.project_name}-root-volume"
        Environment = var.environment
      },
      var.additional_tags
    )
  }

  # User data script (optional - uncomment and modify as needed)
  # user_data = base64encode(file("${path.module}/user-data.sh"))

  tags = merge(
    {
      Name        = "${var.project_name}-ec2-instance"
      Environment = var.environment
    },
    var.additional_tags
  )

  # Ensure instance is created after the internet gateway
  depends_on = [aws_internet_gateway.main]
}

# Create PEM file locally if retrieved from Secrets Manager
resource "local_file" "pem_file" {
  count           = var.use_secrets_manager && var.pem_file_secret_name != "" ? 1 : 0
  content         = local.pem_file_content
  filename        = "${path.module}/${var.key_pair_name}.pem"
  file_permission = "0400"
}

# IAM Role for EC2 Instance (optional)
resource "aws_iam_role" "ec2_role" {
  count = var.create_iam_role ? 1 : 0
  name  = var.iam_role_name != "" ? var.iam_role_name : "${var.project_name}-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(
    {
      Name        = var.iam_role_name != "" ? var.iam_role_name : "${var.project_name}-ec2-role"
      Environment = var.environment
    },
    var.additional_tags
  )
}

# Attach managed policies to the IAM role
resource "aws_iam_role_policy_attachment" "ec2_policies" {
  count      = var.create_iam_role ? length(var.iam_policies) : 0
  role       = aws_iam_role.ec2_role[0].name
  policy_arn = var.iam_policies[count.index]
}

# Custom IAM policy (optional)
resource "aws_iam_role_policy" "custom_policy" {
  count  = var.create_iam_role && var.custom_iam_policy != "" ? 1 : 0
  name   = "${var.project_name}-custom-policy"
  role   = aws_iam_role.ec2_role[0].id
  policy = var.custom_iam_policy
}

# IAM Instance Profile
resource "aws_iam_instance_profile" "ec2_profile" {
  count = var.create_iam_role || var.existing_iam_role_name != "" ? 1 : 0
  name  = var.create_iam_role ? "${aws_iam_role.ec2_role[0].name}-profile" : "${var.existing_iam_role_name}-profile"
  role  = var.create_iam_role ? aws_iam_role.ec2_role[0].name : var.existing_iam_role_name

  tags = merge(
    {
      Name        = var.create_iam_role ? "${aws_iam_role.ec2_role[0].name}-profile" : "${var.existing_iam_role_name}-profile"
      Environment = var.environment
    },
    var.additional_tags
  )
}

# Create Elastic IP (optional)
resource "aws_eip" "main" {
  instance = aws_instance.main.id
  domain   = "vpc"

  tags = merge(
    {
      Name        = "${var.project_name}-eip"
      Environment = var.environment
    },
    var.additional_tags
  )

  depends_on = [aws_internet_gateway.main]
}

# Conditional Identity Center configuration
# Identity Center configuration is now in identity-center-enable.tf

# Conditional Control Tower configuration
# Control Tower configuration is now in control-tower-enable.tf