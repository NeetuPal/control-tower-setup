# VPC Outputs
output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

# Subnet Outputs
output "public_subnet_id" {
  description = "ID of the public subnet"
  value       = aws_subnet.public.id
}

# Security Group Outputs
output "security_group_id" {
  description = "ID of the security group"
  value       = aws_security_group.ec2_sg.id
}

# EC2 Instance Outputs
output "instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.main.id
}

output "instance_arn" {
  description = "ARN of the EC2 instance"
  value       = aws_instance.main.arn
}

output "instance_public_ip" {
  description = "Public IP address of the EC2 instance"
  value       = aws_instance.main.public_ip
}

output "instance_private_ip" {
  description = "Private IP address of the EC2 instance"
  value       = aws_instance.main.private_ip
}

output "instance_public_dns" {
  description = "Public DNS name of the EC2 instance"
  value       = aws_instance.main.public_dns
}

output "instance_private_dns" {
  description = "Private DNS name of the EC2 instance"
  value       = aws_instance.main.private_dns
}

# Elastic IP Outputs
output "elastic_ip" {
  description = "Elastic IP address"
  value       = aws_eip.main.public_ip
}

output "elastic_ip_dns" {
  description = "Public DNS name associated with the Elastic IP"
  value       = aws_eip.main.public_dns
}

# Connection Information
output "ssh_connection_command" {
  description = "SSH command to connect to the instance"
  value       = var.use_secrets_manager && var.pem_file_secret_name != "" ? "ssh -i ${path.module}/${var.key_pair_name}.pem ec2-user@${aws_eip.main.public_ip}" : "ssh -i ${var.key_pair_name}.pem ec2-user@${aws_eip.main.public_ip}"
}

output "pem_file_location" {
  description = "Location of the PEM file (if retrieved from Secrets Manager)"
  value       = var.use_secrets_manager && var.pem_file_secret_name != "" ? "${path.module}/${var.key_pair_name}.pem" : "Not retrieved from Secrets Manager"
}

# Network Information
output "availability_zone" {
  description = "Availability zone where the instance is deployed"
  value       = aws_instance.main.availability_zone
}

# IAM Outputs
output "iam_role_name" {
  description = "Name of the IAM role attached to the instance"
  value       = var.create_iam_role ? aws_iam_role.ec2_role[0].name : var.existing_iam_role_name
}

output "iam_role_arn" {
  description = "ARN of the IAM role attached to the instance"
  value       = var.create_iam_role ? aws_iam_role.ec2_role[0].arn : null
}

output "iam_instance_profile_name" {
  description = "Name of the IAM instance profile"
  value       = var.create_iam_role || var.existing_iam_role_name != "" ? aws_iam_instance_profile.ec2_profile[0].name : null
}