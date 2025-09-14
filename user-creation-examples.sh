#!/bin/bash
# Examples of using the create-aws-user.sh script

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}=== AWS User Creation Examples ===${NC}\n"

echo -e "${GREEN}Example 1: Create user with AWS managed policy${NC}"
echo "./create-aws-user.sh -u terraform-user -p arn:aws:iam::aws:policy/PowerUserAccess -k -s"
echo

echo -e "${GREEN}Example 2: Create user with custom S3 read-only policy${NC}"
echo "./create-aws-user.sh -u s3-reader -f example-policies/s3-read-only.json -n S3ReadOnlyPolicy -k"
echo

echo -e "${GREEN}Example 3: Create user with EC2 start/stop permissions${NC}"
echo "./create-aws-user.sh -u ec2-operator -f example-policies/ec2-start-stop.json -n EC2StartStopPolicy -k -s"
echo

echo -e "${GREEN}Example 4: Create Terraform deployment user${NC}"
echo "./create-aws-user.sh -u terraform-deploy -f example-policies/terraform-deployment.json -n TerraformDeployPolicy -k -s"
echo

echo -e "${GREEN}Example 5: Create user with both managed and custom policies${NC}"
echo "./create-aws-user.sh -u full-access-user -p arn:aws:iam::aws:policy/ReadOnlyAccess -f example-policies/cloudwatch-logs.json -n CloudWatchLogsPolicy -k -s"
echo

echo -e "${GREEN}Example 6: Interactive mode (no arguments)${NC}"
echo "./create-aws-user.sh"
echo

echo -e "${GREEN}Example 7: Create user without access keys${NC}"
echo "./create-aws-user.sh -u monitoring-user -p arn:aws:iam::aws:policy/CloudWatchReadOnlyAccess"
echo

echo -e "${GREEN}Example 8: Create user with custom IAM path${NC}"
echo "./create-aws-user.sh -u app-user --path /applications/ -f example-policies/s3-read-only.json -n S3Access -k"
echo

echo -e "\n${BLUE}Common AWS Managed Policy ARNs:${NC}"
echo "• ReadOnlyAccess: arn:aws:iam::aws:policy/ReadOnlyAccess"
echo "• PowerUserAccess: arn:aws:iam::aws:policy/PowerUserAccess"
echo "• IAMReadOnlyAccess: arn:aws:iam::aws:policy/IAMReadOnlyAccess"
echo "• AmazonEC2ReadOnlyAccess: arn:aws:iam::aws:policy/AmazonEC2ReadOnlyAccess"
echo "• AmazonS3ReadOnlyAccess: arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess"
echo "• CloudWatchReadOnlyAccess: arn:aws:iam::aws:policy/CloudWatchReadOnlyAccess"
echo "• AmazonSSMReadOnlyAccess: arn:aws:iam::aws:policy/AmazonSSMReadOnlyAccess"
echo

echo -e "${BLUE}To run examples:${NC}"
echo "1. Make the script executable: chmod +x create-aws-user.sh"
echo "2. Ensure AWS CLI is configured: aws configure"
echo "3. Run any of the examples above"
echo "4. Check the created credentials file for access keys"