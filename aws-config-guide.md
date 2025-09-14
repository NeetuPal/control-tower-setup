# AWS CLI Configuration Methods for Terraform

This guide covers all the different ways to configure AWS CLI credentials locally for use with Terraform.

## Method 1: AWS Configure Command (Recommended for Development)

### Basic Configuration
```bash
aws configure
```
This will prompt for:
- AWS Access Key ID
- AWS Secret Access Key  
- Default region name
- Default output format

### Profile-based Configuration
```bash
# Configure default profile
aws configure

# Configure named profiles
aws configure --profile production
aws configure --profile staging
aws configure --profile development
```

### Using Profiles with Terraform
```bash
# Set AWS profile environment variable
export AWS_PROFILE=production
terraform apply

# Or specify in provider block
```

## Method 2: Environment Variables

### Basic Environment Variables
```bash
export AWS_ACCESS_KEY_ID="AKIA..."
export AWS_SECRET_ACCESS_KEY="..."
export AWS_DEFAULT_REGION="us-west-2"
export AWS_SESSION_TOKEN="..."  # For temporary credentials
```

### Profile-specific Environment Variables
```bash
export AWS_PROFILE="production"
export AWS_DEFAULT_REGION="us-west-2"
```

### Create Environment File
```bash
# Create .env file
cat > .env << 'EOF'
export AWS_ACCESS_KEY_ID="AKIA..."
export AWS_SECRET_ACCESS_KEY="..."
export AWS_DEFAULT_REGION="us-west-2"
export AWS_PROFILE="default"
EOF

# Source the file
source .env
```

## Method 3: AWS Credentials File

### Location
- **Linux/macOS**: `~/.aws/credentials`
- **Windows**: `C:\Users\USERNAME\.aws\credentials`

### Format
```ini
[default]
aws_access_key_id = AKIA...
aws_secret_access_key = ...

[production]
aws_access_key_id = AKIA...
aws_secret_access_key = ...
region = us-east-1

[staging]
aws_access_key_id = AKIA...
aws_secret_access_key = ...
region = us-west-2
```

### AWS Config File
Location: `~/.aws/config`
```ini
[default]
region = us-west-2
output = json

[profile production]
region = us-east-1
output = table

[profile staging]
region = us-west-2
output = json
```

## Method 4: IAM Roles (EC2/ECS/Lambda)

### For EC2 Instances
```bash
# Attach IAM role to EC2 instance
# No credentials needed - uses instance metadata
```

### For ECS Tasks
```json
{
  "taskRoleArn": "arn:aws:iam::123456789012:role/MyTaskRole"
}
```

## Method 5: AWS SSO (Single Sign-On)

### Configure SSO
```bash
aws configure sso
```

### SSO Login
```bash
aws sso login --profile my-sso-profile
```

### Use with Terraform
```bash
export AWS_PROFILE=my-sso-profile
terraform apply
```

## Method 6: Temporary Credentials (STS)

### Assume Role
```bash
aws sts assume-role \
  --role-arn arn:aws:iam::123456789012:role/MyRole \
  --role-session-name MySession
```

### Use Temporary Credentials
```bash
export AWS_ACCESS_KEY_ID="ASIA..."
export AWS_SECRET_ACCESS_KEY="..."
export AWS_SESSION_TOKEN="..."
```

## Method 7: AWS Vault (Third-party Tool)

### Install AWS Vault
```bash
# macOS
brew install aws-vault

# Linux
curl -L https://github.com/99designs/aws-vault/releases/latest/download/aws-vault-linux-amd64 -o aws-vault
```

### Configure and Use
```bash
aws-vault add production
aws-vault exec production -- terraform apply
```

## Method 8: Terraform Provider Configuration

### Direct in Provider Block
```hcl
provider "aws" {
  access_key = var.aws_access_key
  secret_key = var.aws_secret_key
  region     = var.aws_region
}
```

### Using Shared Credentials File
```hcl
provider "aws" {
  shared_credentials_files = ["~/.aws/credentials"]
  profile                  = "production"
  region                   = var.aws_region
}
```

### Using Environment Variables (Implicit)
```hcl
provider "aws" {
  region = var.aws_region
  # Automatically uses AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY
}
```

## Security Best Practices

### 1. Use IAM Roles When Possible
- EC2 instances should use IAM roles
- Avoid long-term access keys
- Use temporary credentials

### 2. Rotate Access Keys Regularly
```bash
# Create new access key
aws iam create-access-key --user-name MyUser

# Update configuration
aws configure set aws_access_key_id NEW_ACCESS_KEY

# Delete old access key
aws iam delete-access-key --access-key-id OLD_ACCESS_KEY --user-name MyUser
```

### 3. Use Least Privilege Principle
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "ec2:*",
        "vpc:*",
        "iam:PassRole"
      ],
      "Resource": "*"
    }
  ]
}
```

### 4. Enable MFA for Sensitive Operations
```bash
aws sts get-session-token --serial-number arn:aws:iam::123456789012:mfa/user --token-code 123456
```

## Troubleshooting

### Check Current Configuration
```bash
aws configure list
aws sts get-caller-identity
aws configure list-profiles
```

### Debug Credential Chain
```bash
export AWS_SDK_LOAD_CONFIG=1
terraform apply
```

### Common Issues
1. **Profile not found**: Check `~/.aws/credentials` and `~/.aws/config`
2. **Region not set**: Set `AWS_DEFAULT_REGION` or configure region
3. **Permissions denied**: Verify IAM policies
4. **Token expired**: Refresh temporary credentials

## Terraform-Specific Considerations

### Credential Precedence (Highest to Lowest)
1. Provider block parameters
2. Environment variables
3. Shared credentials file
4. EC2 instance profile
5. ECS task role

### Multiple Provider Configurations
```hcl
provider "aws" {
  alias  = "us-east-1"
  region = "us-east-1"
}

provider "aws" {
  alias   = "production"
  profile = "production"
  region  = "us-west-2"
}

resource "aws_instance" "example" {
  provider = aws.production
  # ...
}
```

## Recommended Approaches

### For Development
1. Use `aws configure` with profiles
2. Set `AWS_PROFILE` environment variable
3. Keep credentials in `~/.aws/credentials`

### For CI/CD
1. Use environment variables
2. Use IAM roles when running on AWS
3. Use temporary credentials with STS

### For Production
1. Use IAM roles exclusively
2. Avoid long-term access keys
3. Implement credential rotation
4. Use AWS SSO for human access