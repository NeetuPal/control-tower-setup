# Terraform AWS Provider Configuration Examples

# Example 1: Default Provider (uses AWS CLI default configuration)
provider "aws" {
  region = var.aws_region
  # Automatically uses:
  # - AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY environment variables
  # - ~/.aws/credentials default profile
  # - EC2 instance profile (if running on EC2)
}

# Example 2: Profile-based Provider
provider "aws" {
  alias   = "production"
  profile = "production"
  region  = "us-east-1"
  
  # Uses specific profile from ~/.aws/credentials
  # [production]
  # aws_access_key_id = AKIA...
  # aws_secret_access_key = ...
}

# Example 3: Direct Credentials (Not Recommended for Production)
provider "aws" {
  alias      = "direct"
  access_key = var.aws_access_key
  secret_key = var.aws_secret_key
  region     = var.aws_region
}

# Example 4: Shared Credentials File with Custom Path
provider "aws" {
  alias                    = "custom_creds"
  shared_credentials_files = ["/custom/path/to/credentials"]
  profile                  = "custom-profile"
  region                   = var.aws_region
}

# Example 5: Assume Role Provider
provider "aws" {
  alias  = "assume_role"
  region = var.aws_region
  
  assume_role {
    role_arn     = "arn:aws:iam::123456789012:role/TerraformRole"
    session_name = "terraform-session"
    external_id  = "unique-external-id"
  }
}

# Example 6: Multiple Region Providers
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

provider "aws" {
  alias  = "us_west_2"
  region = "us-west-2"
}

provider "aws" {
  alias  = "eu_west_1"
  region = "eu-west-1"
}

# Example 7: Environment-specific Providers
provider "aws" {
  alias   = "development"
  profile = "dev"
  region  = "us-west-2"
  
  default_tags {
    tags = {
      Environment = "development"
      ManagedBy   = "terraform"
    }
  }
}

provider "aws" {
  alias   = "staging"
  profile = "staging"
  region  = "us-west-2"
  
  default_tags {
    tags = {
      Environment = "staging"
      ManagedBy   = "terraform"
    }
  }
}

provider "aws" {
  alias   = "production"
  profile = "prod"
  region  = "us-east-1"
  
  default_tags {
    tags = {
      Environment = "production"
      ManagedBy   = "terraform"
    }
  }
}

# Example 8: Provider with Custom Endpoints (for LocalStack testing)
provider "aws" {
  alias                       = "localstack"
  access_key                  = "test"
  secret_key                  = "test"
  region                      = "us-east-1"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
  
  endpoints {
    ec2 = "http://localhost:4566"
    s3  = "http://localhost:4566"
    iam = "http://localhost:4566"
  }
}

# Example 9: Provider with STS Endpoint Configuration
provider "aws" {
  alias  = "custom_sts"
  region = var.aws_region
  
  endpoints {
    sts = "https://sts.amazonaws.com"
  }
  
  assume_role {
    role_arn     = var.assume_role_arn
    session_name = "terraform"
  }
}

# Example 10: Provider with Maximum Retries and Custom User Agent
provider "aws" {
  alias           = "resilient"
  region          = var.aws_region
  max_retries     = 10
  allowed_account_ids = ["123456789012"]
  forbidden_account_ids = ["999999999999"]
  
  default_tags {
    tags = {
      CreatedBy = "terraform"
      Project   = var.project_name
    }
  }
}

# Variables for provider configuration
variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-west-2"
}

variable "aws_access_key" {
  description = "AWS access key"
  type        = string
  sensitive   = true
  default     = ""
}

variable "aws_secret_key" {
  description = "AWS secret key"
  type        = string
  sensitive   = true
  default     = ""
}

variable "assume_role_arn" {
  description = "ARN of the role to assume"
  type        = string
  default     = ""
}

variable "project_name" {
  description = "Project name for tagging"
  type        = string
  default     = "terraform-project"
}

# Usage examples in resources
resource "aws_instance" "default_provider" {
  # Uses default provider
  ami           = "ami-0c02fb55956c7d316"
  instance_type = "t2.micro"
}

resource "aws_instance" "production_provider" {
  # Uses production provider
  provider      = aws.production
  ami           = "ami-0c02fb55956c7d316"
  instance_type = "t2.micro"
}

resource "aws_s3_bucket" "multi_region" {
  # Uses us-east-1 provider
  provider = aws.us_east_1
  bucket   = "my-bucket-us-east-1"
}

resource "aws_s3_bucket" "west_coast" {
  # Uses us-west-2 provider
  provider = aws.us_west_2
  bucket   = "my-bucket-us-west-2"
}