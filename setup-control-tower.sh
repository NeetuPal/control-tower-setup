#!/bin/bash
# Setup script for AWS Control Tower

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
    
    # Check if this is the management account
    ORG_INFO=$(aws organizations describe-organization 2>/dev/null || echo "")
    if [[ -z "$ORG_INFO" ]]; then
        print_error "This account is not the AWS Organizations management account"
        print_info "Control Tower must be deployed from the management account"
        exit 1
    fi
    print_success "This is the AWS Organizations management account"
}

# Check Control Tower prerequisites
check_control_tower_prerequisites() {
    print_header "Checking Control Tower Prerequisites"
    
    # Check if Control Tower is already enabled
    CT_STATUS=$(aws controltower get-landing-zone 2>/dev/null || echo "NOT_FOUND")
    if [[ "$CT_STATUS" != "NOT_FOUND" ]]; then
        print_warning "Control Tower is already enabled"
        return 0
    fi
    
    # Check region requirements
    CURRENT_REGION=$(aws configure get region)
    if [[ "$CURRENT_REGION" != "us-east-1" && "$CURRENT_REGION" != "us-west-2" && "$CURRENT_REGION" != "eu-west-1" ]]; then
        print_warning "Control Tower is typically deployed in us-east-1, us-west-2, or eu-west-1"
        print_info "Current region: $CURRENT_REGION"
    fi
    
    # Check account limits
    ACCOUNT_COUNT=$(aws organizations list-accounts --query 'length(Accounts)' --output text)
    print_info "Current account count: $ACCOUNT_COUNT"
    
    if [[ $ACCOUNT_COUNT -gt 100 ]]; then
        print_warning "You have $ACCOUNT_COUNT accounts. Control Tower works best with fewer accounts initially"
    fi
    
    print_success "Control Tower prerequisites check completed"
}

# Enable Control Tower (manual step guidance)
enable_control_tower_manual() {
    print_header "Enabling Control Tower (Manual Step Required)"
    
    print_warning "Control Tower must be enabled manually in the AWS Console"
    print_info "Steps to enable Control Tower:"
    echo "1. Go to: https://console.aws.amazon.com/controltower/home/dashboard"
    echo "2. Click 'Set up landing zone'"
    echo "3. Choose your home region (recommended: us-east-1)"
    echo "4. Configure organizational units:"
    echo "   - Security OU: For audit and log archive accounts"
    echo "   - Sandbox OU: For development and testing"
    echo "5. Review and launch (takes 60-90 minutes)"
    echo
    
    read -p "Press Enter after enabling Control Tower in the console..."
    
    # Verify Control Tower is enabled
    print_info "Verifying Control Tower status..."
    for i in {1..10}; do
        CT_STATUS=$(aws controltower get-landing-zone 2>/dev/null || echo "NOT_FOUND")
        if [[ "$CT_STATUS" != "NOT_FOUND" ]]; then
            print_success "Control Tower is now enabled"
            return 0
        fi
        echo "Waiting for Control Tower to be enabled... ($i/10)"
        sleep 30
    done
    
    print_error "Control Tower is still not enabled. Please check the console."
    exit 1
}

# Create Terraform configuration
create_terraform_config() {
    print_header "Creating Terraform Configuration"
    
    # Get account and organization information
    ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
    ORG_ID=$(aws organizations describe-organization --query Organization.Id --output text)
    
    # Get user input
    read -p "Enter admin email for notifications: " ADMIN_EMAIL
    read -p "Enter production account email: " PROD_EMAIL
    read -p "Enter staging account email: " STAGING_EMAIL
    read -p "Enter development account email: " DEV_EMAIL
    
    # Create customized tfvars file
    cat > terraform-control-tower.tfvars << EOF
# AWS Control Tower Configuration
enable_control_tower = true

# Control Tower Version
control_tower_version = "3.3"

# Governed Regions
control_tower_governed_regions = [
  "us-east-1",
  "us-west-2"
]

# Account Configuration
control_tower_log_archive_account_id = ""  # Auto-created
control_tower_audit_account_id       = ""  # Auto-created

# Logging Configuration
control_tower_log_retention_days        = 2555  # 7 years
control_tower_access_log_retention_days = 3653  # 10 years

# Features
control_tower_access_management_enabled = true
control_tower_enable_account_factory   = true
control_tower_enable_customizations    = false

# Account Factory - New Accounts to Create
control_tower_accounts = {
  "production" = {
    name                = "Production"
    email               = "$PROD_EMAIL"
    organizational_unit = "arn:aws:organizations::$ACCOUNT_ID:ou/o-$ORG_ID/ou-workloads"
    account_type        = "production"
    additional_tags = {
      Environment = "production"
      CostCenter  = "engineering"
    }
  }
  
  "staging" = {
    name                = "Staging"
    email               = "$STAGING_EMAIL"
    organizational_unit = "arn:aws:organizations::$ACCOUNT_ID:ou/o-$ORG_ID/ou-workloads"
    account_type        = "staging"
    additional_tags = {
      Environment = "staging"
      CostCenter  = "engineering"
    }
  }
  
  "development" = {
    name                = "Development"
    email               = "$DEV_EMAIL"
    organizational_unit = "arn:aws:organizations::$ACCOUNT_ID:ou/o-$ORG_ID/ou-sandbox"
    account_type        = "development"
    additional_tags = {
      Environment = "development"
      CostCenter  = "engineering"
    }
  }
}

# Compliance Configuration
control_tower_compliance_config = {
  enable_config_rules         = true
  enable_cloudtrail_insights = false
  enable_security_hub        = true
  enable_guardduty           = true
  enable_macie              = false
  notification_email        = "$ADMIN_EMAIL"
}

# Cost Management
control_tower_cost_management = {
  enable_cost_anomaly_detection = true
  enable_budgets               = true
  monthly_budget_limit         = 1000
  budget_notification_email    = "$ADMIN_EMAIL"
}

# Project Configuration
project_name = "my-organization"
environment  = "production"

# Additional Tags
additional_tags = {
  Owner      = "Platform Team"
  Department = "Engineering"
  ManagedBy  = "terraform"
}
EOF
    
    print_success "Terraform configuration created: terraform-control-tower.tfvars"
}

# Deploy Control Tower configuration
deploy_control_tower() {
    print_header "Deploying Control Tower Configuration"
    
    # Initialize Terraform
    print_info "Initializing Terraform..."
    terraform init
    
    # Plan deployment
    print_info "Planning deployment..."
    terraform plan -var-file="terraform-control-tower.tfvars"
    
    read -p "Do you want to apply these changes? (y/n): " -n 1 -r
    echo
    
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        print_info "Applying Terraform configuration..."
        terraform apply -var-file="terraform-control-tower.tfvars" -auto-approve
        print_success "Control Tower configuration deployed successfully"
        
        # Show outputs
        print_header "Deployment Summary"
        terraform output
    else
        print_info "Deployment cancelled"
    fi
}

# Show usage instructions
show_usage_instructions() {
    print_header "Control Tower Usage Instructions"
    
    echo "1. Access Control Tower Dashboard:"
    terraform output control_tower_dashboard_url 2>/dev/null || echo "   https://console.aws.amazon.com/controltower/home/dashboard"
    
    echo
    echo "2. Account Factory:"
    terraform output account_factory_url 2>/dev/null || echo "   https://console.aws.amazon.com/controltower/home/accountfactory"
    
    echo
    echo "3. Organizations Console:"
    terraform output organizations_console_url 2>/dev/null || echo "   https://console.aws.amazon.com/organizations/v2/home/dashboard"
    
    echo
    echo "4. Next Steps:"
    echo "   - Review guardrails and enable additional controls"
    echo "   - Set up AWS SSO for centralized access"
    echo "   - Configure Account Factory for automated provisioning"
    echo "   - Set up monitoring and alerting"
    echo "   - Review cost management and budgets"
    
    echo
    echo "5. Cost Estimate:"
    echo "   - Base cost: ~$3 per account per month"
    echo "   - Additional costs for CloudTrail, Config, and other services"
    echo "   - Monitor costs in AWS Cost Explorer"
}

# Main menu
main_menu() {
    while true; do
        print_header "AWS Control Tower Setup"
        echo "1. Check prerequisites"
        echo "2. Check Control Tower prerequisites"
        echo "3. Enable Control Tower (manual step)"
        echo "4. Create Terraform configuration"
        echo "5. Deploy Control Tower configuration"
        echo "6. Show usage instructions"
        echo "7. Exit"
        
        read -p "Choose an option (1-7): " choice
        
        case $choice in
            1) check_prerequisites ;;
            2) check_control_tower_prerequisites ;;
            3) enable_control_tower_manual ;;
            4) create_terraform_config ;;
            5) deploy_control_tower ;;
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