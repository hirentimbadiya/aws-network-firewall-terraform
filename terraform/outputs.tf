#--------------------------------------------------------------
# General Outputs
#--------------------------------------------------------------

output "aws_account_id" {
  description = "AWS account ID used for the deployment"
  value       = data.aws_caller_identity.current.account_id
}

output "aws_region" {
  description = "AWS region where resources are deployed"
  value       = data.aws_region.current.region
}

output "name_prefix" {
  description = "Common resource name prefix"
  value       = local.name_prefix
}

#--------------------------------------------------------------
# VPC Outputs
#--------------------------------------------------------------

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_arn" {
  description = "ARN of the VPC"
  value       = aws_vpc.main.arn
}

output "vpc_cidr" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "internet_gateway_id" {
  description = "ID of the Internet Gateway"
  value       = aws_internet_gateway.main.id
}

output "public_subnet_ids" {
  description = "IDs of public subnets"
  value       = aws_subnet.public[*].id
}

output "public_subnet_ids_by_az" {
  description = "Map of availability zone to public subnet ID"
  value       = { for subnet in aws_subnet.public : subnet.availability_zone => subnet.id }
}

output "public_subnet_cidrs_by_az" {
  description = "Map of availability zone to public subnet CIDR block"
  value       = { for subnet in aws_subnet.public : subnet.availability_zone => subnet.cidr_block }
}

output "private_subnet_ids" {
  description = "IDs of private subnets"
  value       = aws_subnet.private[*].id
}

output "private_subnet_ids_by_az" {
  description = "Map of availability zone to private subnet ID"
  value       = { for subnet in aws_subnet.private : subnet.availability_zone => subnet.id }
}

output "private_subnet_cidrs_by_az" {
  description = "Map of availability zone to private subnet CIDR block"
  value       = { for subnet in aws_subnet.private : subnet.availability_zone => subnet.cidr_block }
}

output "firewall_subnet_ids" {
  description = "IDs of firewall subnets"
  value       = var.enable_firewall ? aws_subnet.firewall[*].id : []
}

output "firewall_subnet_ids_by_az" {
  description = "Map of availability zone to firewall subnet ID"
  value       = var.enable_firewall ? { for subnet in aws_subnet.firewall : subnet.availability_zone => subnet.id } : {}
}

output "firewall_subnet_cidrs_by_az" {
  description = "Map of availability zone to firewall subnet CIDR block"
  value       = var.enable_firewall ? { for subnet in aws_subnet.firewall : subnet.availability_zone => subnet.cidr_block } : {}
}

output "nat_gateway_id" {
  description = "ID of the NAT Gateway"
  value       = aws_nat_gateway.main.id
}

output "nat_gateway_eip_allocation_id" {
  description = "Elastic IP allocation ID attached to the NAT Gateway"
  value       = aws_eip.nat.id
}

output "nat_gateway_ip" {
  description = "Public IP of the NAT Gateway"
  value       = aws_eip.nat.public_ip
}

#--------------------------------------------------------------
# Network Firewall Outputs
#--------------------------------------------------------------

output "firewall_id" {
  description = "ID of the Network Firewall"
  value       = var.enable_firewall ? aws_networkfirewall_firewall.main[0].id : null
}

output "firewall_name" {
  description = "Name of the Network Firewall"
  value       = var.enable_firewall ? aws_networkfirewall_firewall.main[0].name : null
}

output "firewall_arn" {
  description = "ARN of the Network Firewall"
  value       = var.enable_firewall ? aws_networkfirewall_firewall.main[0].arn : null
}

output "firewall_endpoints" {
  description = "Map of availability zone to firewall endpoint ID"
  value       = local.firewall_endpoints
}

output "firewall_policy_arn" {
  description = "ARN of the firewall policy"
  value       = var.enable_firewall ? aws_networkfirewall_firewall_policy.main[0].arn : null
}

output "firewall_policy_name" {
  description = "Name of the firewall policy"
  value       = var.enable_firewall ? aws_networkfirewall_firewall_policy.main[0].name : null
}

output "egress_allow_rule_group_arn" {
  description = "ARN of the egress allowlist rule group"
  value       = var.enable_firewall ? aws_networkfirewall_rule_group.egress_allow[0].arn : null
}

output "internal_traffic_rule_group_arn" {
  description = "ARN of the internal traffic rule group"
  value       = var.enable_firewall ? aws_networkfirewall_rule_group.internal_traffic[0].arn : null
}

#--------------------------------------------------------------
# Route Table Outputs
#--------------------------------------------------------------

output "public_route_table_ids" {
  description = "IDs of public route tables"
  value       = aws_route_table.public[*].id
}

output "private_route_table_id" {
  description = "ID of private route table"
  value       = aws_route_table.private.id
}

output "firewall_route_table_id" {
  description = "ID of firewall route table"
  value       = var.enable_firewall ? aws_route_table.firewall[0].id : null
}

output "igw_route_table_id" {
  description = "ID of IGW route table (for ingress inspection)"
  value       = var.enable_firewall ? aws_route_table.igw[0].id : null
}

#--------------------------------------------------------------
# Logging Outputs
#--------------------------------------------------------------

output "firewall_log_group_name" {
  description = "Name of the CloudWatch Log Group for firewall logs"
  value       = var.enable_firewall && var.firewall_logging_enabled ? aws_cloudwatch_log_group.firewall[0].name : null
}

output "firewall_log_group_arn" {
  description = "ARN of the CloudWatch Log Group for firewall logs"
  value       = var.enable_firewall && var.firewall_logging_enabled ? aws_cloudwatch_log_group.firewall[0].arn : null
}

output "vpc_flow_log_group_name" {
  description = "Name of the CloudWatch Log Group for VPC flow logs"
  value       = aws_cloudwatch_log_group.vpc_flow_logs.name
}

output "vpc_flow_log_group_arn" {
  description = "ARN of the CloudWatch Log Group for VPC flow logs"
  value       = aws_cloudwatch_log_group.vpc_flow_logs.arn
}

output "vpc_flow_log_id" {
  description = "ID of the VPC Flow Log"
  value       = aws_flow_log.main.id
}

output "vpc_flow_logs_role_arn" {
  description = "ARN of the IAM role used by VPC Flow Logs"
  value       = aws_iam_role.vpc_flow_logs.arn
}
