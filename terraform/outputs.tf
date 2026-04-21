#--------------------------------------------------------------
# VPC Outputs
#--------------------------------------------------------------

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "public_subnet_ids" {
  description = "IDs of public subnets"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of private subnets"
  value       = aws_subnet.private[*].id
}

output "firewall_subnet_ids" {
  description = "IDs of firewall subnets"
  value       = var.enable_firewall ? aws_subnet.firewall[*].id : []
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

output "vpc_flow_log_group_name" {
  description = "Name of the CloudWatch Log Group for VPC flow logs"
  value       = aws_cloudwatch_log_group.vpc_flow_logs.name
}
