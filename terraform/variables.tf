#--------------------------------------------------------------
# General Configuration
#--------------------------------------------------------------

variable "project_name" {
  description = "Name of the project - used for resource naming"
  type        = string
  default     = "project"
}

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "us-east-1"
}

#--------------------------------------------------------------
# VPC Configuration
#--------------------------------------------------------------

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.100.0.0/16"
}

variable "availability_zones" {
  description = "List of availability zones to use"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (one per AZ)"
  type        = list(string)
  default     = ["10.100.1.0/24", "10.100.2.0/24", "10.100.3.0/24"]
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets (one per AZ)"
  type        = list(string)
  default     = ["10.100.64.0/24", "10.100.65.0/24", "10.100.66.0/24"]
}

variable "firewall_subnet_cidrs" {
  description = "CIDR blocks for firewall subnets (one per AZ)"
  type        = list(string)
  default     = ["10.100.200.0/28", "10.100.200.16/28", "10.100.200.32/28"]
}

#--------------------------------------------------------------
# Network Firewall Configuration
#--------------------------------------------------------------

variable "enable_firewall" {
  description = "Whether to deploy AWS Network Firewall"
  type        = bool
  default     = true
}

variable "enable_strict_mode" {
  description = "Enable strict mode to DROP traffic not matching any rule. Set to false initially for testing."
  type        = bool
  default     = false
}

variable "delete_protection" {
  description = "Enable deletion protection for the firewall"
  type        = bool
  default     = false
}

variable "firewall_logging_enabled" {
  description = "Enable logging for the Network Firewall"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Number of days to retain firewall logs"
  type        = number
  default     = 14
}

#--------------------------------------------------------------
# Egress Domain Allowlist
#--------------------------------------------------------------

variable "allowed_domains" {
  description = "List of domains to allow for egress traffic (HTTP/HTTPS)"
  type        = list(string)
  default = [
    # AWS Services
    ".amazonaws.com",
    ".aws.amazon.com",

    # Package Managers
    "pypi.org",
    "files.pythonhosted.org",
    "registry.npmjs.org",
    "repo1.maven.org",

    # Container Registries
    "auth.docker.io",
    "registry-1.docker.io",
    "production.cloudflare.docker.com",

    # Linux Updates
    ".ubuntu.com",
    ".debian.org",

    # Common Development Tools
    ".github.com",
    ".githubusercontent.com",
    "api.github.com",
  ]
}

#--------------------------------------------------------------
# Tags
#--------------------------------------------------------------

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    ManagedBy = "Terraform"
    Project   = "aws-network-firewall-demo"
  }
}
