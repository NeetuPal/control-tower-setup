#!/bin/bash
# Setup script for AWS IAM Identity Center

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
    print_success "AWS credentials are configured"
    
    # Check if Identity Center is enabled
    if ! aws sso-admin list-instances &> /dev/null; then
        print_error "IAM Identity Center is not enabled in this account"
        print_info "Please enable IAM Identity Center in the AWS Console first"
        exit 1
    fi
    print_success "IAM Identity Center is enabled"
}

# Enable Identity Center
enable_identity_center() {
    print_header "Enabling IAM Identity Center"
    
    # Check if already enabled
    INSTANCES=$(aws sso-admin list-instances --query 'Instances[0].InstanceArn' --output text 2>/dev/null)
    
    if [[ "$INSTANCES" != "None" && "$INSTANCES" != "" ]]; then
        print_success "IAM Identity Center is already enabled"
        echo "Instance ARN: $INSTANCES"
        return 0
    fi
    
    print_warning "IAM Identity Center needs to be enabled manually in the AWS Console"
    print_info "Go to: https://console.aws.amazon.com/singlesignon/home"
    print_info "Click 'Enable AWS SSO' and follow the setup wizard"
    
    read -p "Press Enter after enabling IAM Identity Center..."
    
    # Verify it's enabled
    INSTANCES=$(aws sso-admin list-instances --query 'Instances[0].InstanceArn' --output text 2>/dev/null)
    if [[ "$INSTANCES" == "None" || "$INSTANCES" == "" ]]; then
        print_error "IAM Identity Center is still not enabled"
        exit 1
    fi
    
    print_success "IAM Identity Center is now enabled"
}

# Configure AWS CLI for SSO
configure_sso_profile() {
    print_header "Configuring AWS CLI SSO Profile"
    
    read -p "Enter SSO profile name (default: sso): " SSO_PROFILE
    SSO_PROFILE=${SSO_PROFILE:-"sso"}
    
    read -p "Enter SSO start URL: " SSO_START_URL
    read -p "Enter SSO region (default: us-east-1): " SSO_REGION
    SSO_REGION=${SSO_REGION:-"us-east-1"}
    
    read -p "Enter account ID: " ACCOUNT_ID
    read -p "Enter role name (default: AdministratorAccess): " ROLE_NAME
    ROLE_NAME=${ROLE_NAME:-"AdministratorAccess"}
    
    read -p "Enter CLI default region (default: us-west-2): " CLI_REGION
    CLI_REGION=${CLI_REGION:-"us-west-2"}
    
    # Configure the profile
    aws configure set sso_start_url "$SSO_START_URL" --profile "$SSO_PROFILE"
    aws configure set sso_region "$SSO_REGION" --profile "$SSO_PROFILE"
    aws configure set sso_account_id "$ACCOUNT_ID" --profile "$SSO_PROFILE"
    aws configure set sso_role_name "$ROLE_NAME" --profile "$SSO_PROFILE"
    aws configure set region "$CLI_REGION" --profile "$SSO_PROFILE"
    aws configure set output "json" --profile "$SSO_PROFILE"
    
    print_success "SSO profile '$SSO_PROFILE' configured"
    
    # Test login
    print_info "Testing SSO login..."
    if aws sso login --profile "$SSO_PROFILE"; then
        print_success "SSO login successful"
    else
        print_warning "SSO login failed - you can try again later with: aws sso login --profile $SSO_PROFILE"
    fi
}

# Create Terraform configuration
create_terraform_config() {
    print_header "Creating Terraform Configuration"
    
    read -p "Enter your AWS account ID: " ACCOUNT_ID
    read -p "Enter admin email: " ADMIN_EMAIL
    read -p "Enter developer email: " DEV_EMAIL
    
    # Create terraform.tfvars for Identity Center
    cat > terraform-identity-center.tfvars << EOF
# IAM Identity Center Configuration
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
}

# SSO Groups
sso_groups = {
  "Administrators" = {
    description = "Full administrative access"
    members     = ["admin.user"]
  }
  "Developers" = {
    description = "Development team access"
    members     = ["dev.user"]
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
  "DeveloperAccess" = {
    description      = "Developer access"
    session_duration = "PT8H"
    managed_policies = [
      "arn:aws:iam::aws:policy/PowerUserAccess"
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
    permission_set = "DeveloperAccess"
    principals = [
      {
        type = "GROUP"
        name = "Developers"
      }
    ]
  }
]
EOF
    
    print_success "Terraform configuration created: terraform-identity-center.tfvars"
}

# Deploy Identity Center configuration
deploy_identity_center() {
    print_header "Deploying Identity Center Configuration"
    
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
        print_success "Identity Center configuration deployed successfully"
        
        # Show outputs
        print_header "Deployment Summary"
        terraform output
    else
        print_info "Deployment cancelled"
    fi
}

# Show usage instructions
show_usage_instructions() {
    print_header "Usage Instructions"
    
    echo "1. Users can access AWS through the SSO portal:"
    terraform output sso_portal_url 2>/dev/null || echo "   Check AWS Console for SSO portal URL"
    
    echo
    echo "2. Configure AWS CLI profiles for users:"
    echo "   aws configure sso --profile admin"
    echo "   aws configure sso --profile developer"
    
    echo
    echo "3. Login with SSO:"
    echo "   aws sso login --profile admin"
    echo "   aws sso login --profile developer"
    
    echo
    echo "4. Use profiles with AWS CLI:"
    echo "   aws s3 ls --profile admin"
    echo "   aws ec2 describe-instances --profile developer"
    
    echo
    echo "5. Use with Terraform:"
    echo "   export AWS_PROFILE=admin"
    echo "   terraform plan"
}

# Main menu
main_menu() {
    while true; do
        print_header "AWS IAM Identity Center Setup"
        echo "1. Check prerequisites"
        echo "2. Enable Identity Center (manual step)"
        echo "3. Configure AWS CLI SSO profile"
        echo "4. Create Terraform configuration"
        echo "5. Deploy Identity Center configuration"
        echo "6. Show usage instructions"
        echo "7. Exit"
        
        read -p "Choose an option (1-7): " choice
        
        case $choice in
            1) check_prerequisites ;;
            2) enable_identity_center ;;
            3) configure_sso_profile ;;
            4) create_terraform_config ;;
            5) deploy_identity_center ;;
            6) show_usage_instructions ;;
            7) echo "Goodbye!"; exit 0 ;;
            *) print_error "Invalid option" ;;
        esac
        
        echo
        read -p "Press Enter to continue..."
    done
}

# Run main menu
main_menu