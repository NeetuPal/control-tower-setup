#!/bin/bash
# Script to enable and configure IAM Identity Center

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_header() {
    echo -e "\n${BLUE}=== $1 ===${NC}"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    print_header "Checking Prerequisites"
    
    # Check AWS CLI
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed"
        exit 1
    fi
    print_success "AWS CLI is installed"
    
    # Check Terraform
    if ! command -v terraform &> /dev/null; then
        print_error "Terraform is not installed"
        exit 1
    fi
    print_success "Terraform is installed"
    
    # Check AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS credentials not configured"
        exit 1
    fi
    
    ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
    print_success "AWS credentials configured for account: $ACCOUNT_ID"
}

# Check if Identity Center is enabled
check_identity_center() {
    print_header "Checking IAM Identity Center Status"
    
    # Try to list SSO instances
    if aws sso-admin list-instances &> /dev/null; then
        INSTANCES=$(aws sso-admin list-instances --query 'Instances[0].InstanceArn' --output text 2>/dev/null)
        
        if [[ "$INSTANCES" != "None" && "$INSTANCES" != "" ]]; then
            print_success "IAM Identity Center is enabled"
            echo "Instance ARN: $INSTANCES"
            return 0
        fi
    fi
    
    print_warning "IAM Identity Center is not enabled"
    return 1
}

# Enable Identity Center (manual step)
enable_identity_center() {
    print_header "Enabling IAM Identity Center"
    
    print_warning "IAM Identity Center must be enabled manually in the AWS Console"
    print_info "Steps to enable:"
    echo "1. Go to: https://console.aws.amazon.com/singlesignon/home"
    echo "2. Click 'Enable AWS SSO'"
    echo "3. Choose your identity source (AWS SSO or external)"
    echo "4. Complete the setup wizard"
    echo
    
    read -p "Press Enter after enabling IAM Identity Center in the console..."
    
    # Verify it's enabled
    if check_identity_center; then
        print_success "IAM Identity Center is now enabled and ready for Terraform"
    else
        print_error "IAM Identity Center is still not enabled"
        exit 1
    fi
}

# Create Terraform configuration
create_terraform_config() {
    print_header "Creating Terraform Configuration"
    
    # Get account ID
    ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
    
    # Get user input
    read -p "Enter admin email address: " ADMIN_EMAIL
    read -p "Enter developer email address: " DEV_EMAIL
    read -p "Enter readonly user email address: " READONLY_EMAIL
    
    # Create customized tfvars file
    cat > terraform-identity-center.tfvars << EOF
# Enable IAM Identity Center
enable_identity_center = true

# SSO Users
sso_users = {
  "admin.user" = {
    display_name = "Admin User"
    given_name   = "Admin"
    family_name  = "User"
    email        = "$ADMIN_EMAIL"
  }
  "dev.user" = {
    display_name = "Developer User"
    given_name   = "Developer"
    family_name  = "User"
    email        = "$DEV_EMAIL"
  }
  "readonly.user" = {
    display_name = "ReadOnly User"
    given_name   = "ReadOnly"
    family_name  = "User"
    email        = "$READONLY_EMAIL"
  }
}

# SSO Groups
sso_groups = {
  "Administrators" = {
    description = "Full administrative access to AWS accounts"
    members     = ["admin.user"]
  }
  "Developers" = {
    description = "Development team with PowerUser access"
    members     = ["dev.user"]
  }
  "ReadOnlyUsers" = {
    description = "Read-only access to AWS resources"
    members     = ["readonly.user"]
  }
}

# Permission Sets
sso_permission_sets = {
  "AdministratorAccess" = {
    description      = "Full administrative access"
    session_duration = "PT12H"
    managed_policies = [
      "arn:aws:iam::aws:policy/AdministratorAccess"
    ]
  }
  "PowerUserAccess" = {
    description      = "Power user access for developers"
    session_duration = "PT8H"
    managed_policies = [
      "arn:aws:iam::aws:policy/PowerUserAccess"
    ]
  }
  "ReadOnlyAccess" = {
    description      = "Read-only access to AWS resources"
    session_duration = "PT4H"
    managed_policies = [
      "arn:aws:iam::aws:policy/ReadOnlyAccess"
    ]
  }
}

# Account Assignments
sso_account_assignments = [
  {
    account_id     = "$ACCOUNT_ID"
    permission_set = "AdministratorAccess"
    principals = [
      {
        type = "GROUP"
        name = "Administrators"
      }
    ]
  },
  {
    account_id     = "$ACCOUNT_ID"
    permission_set = "PowerUserAccess"
    principals = [
      {
        type = "GROUP"
        name = "Developers"
      }
    ]
  },
  {
    account_id     = "$ACCOUNT_ID"
    permission_set = "ReadOnlyAccess"
    principals = [
      {
        type = "GROUP"
        name = "ReadOnlyUsers"
      }
    ]
  }
]
EOF
    
    print_success "Terraform configuration created: terraform-identity-center.tfvars"
}

# Deploy with Terraform
deploy_terraform() {
    print_header "Deploying IAM Identity Center with Terraform"
    
    # Initialize Terraform
    print_info "Initializing Terraform..."
    terraform init
    
    # Plan deployment
    print_info "Planning deployment..."
    terraform plan -var-file="terraform-identity-center.tfvars"
    
    read -p "Do you want to apply these changes? (y/n): " -n 1 -r
    echo
    
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        print_info "Applying Terraform configuration..."
        terraform apply -var-file="terraform-identity-center.tfvars" -auto-approve
        print_success "IAM Identity Center deployed successfully!"
        
        # Show outputs
        print_header "Deployment Summary"
        terraform output
    else
        print_info "Deployment cancelled"
    fi
}

# Show usage instructions
show_usage() {
    print_header "Usage Instructions"
    
    echo "1. Access the SSO Portal:"
    terraform output sso_portal_url 2>/dev/null || echo "   Check AWS Console for SSO portal URL"
    
    echo
    echo "2. Configure AWS CLI profiles:"
    echo "   aws configure sso --profile admin"
    echo "   aws configure sso --profile developer"
    echo "   aws configure sso --profile readonly"
    
    echo
    echo "3. Login with SSO:"
    echo "   aws sso login --profile admin"
    
    echo
    echo "4. Use with AWS CLI:"
    echo "   aws s3 ls --profile admin"
    echo "   aws ec2 describe-instances --profile developer"
    
    echo
    echo "5. Use with Terraform:"
    echo "   export AWS_PROFILE=admin"
    echo "   terraform plan"
}

# Main execution
main() {
    print_header "IAM Identity Center Setup with Terraform"
    
    check_prerequisites
    
    if ! check_identity_center; then
        enable_identity_center
    fi
    
    create_terraform_config
    deploy_terraform
    show_usage
    
    print_success "Setup complete!"
}

# Run main function
main "$@"