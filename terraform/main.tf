#--------------------------------------------------------------
# AWS Network Firewall - Egress Filtering Demo
#
# This Terraform configuration deploys:
# - VPC with public, private, and firewall subnets
# - AWS Network Firewall with domain-based egress filtering
# - Proper routing to inspect all egress traffic
#
# Author: Hiren Timbadiya
# License: MIT
#--------------------------------------------------------------

terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = var.tags
  }
}

#--------------------------------------------------------------
# Local Values
#--------------------------------------------------------------

locals {
  name_prefix = "${var.project_name}-${var.environment}"

  # Common tags for all resources
  common_tags = merge(var.tags, {
    Environment = var.environment
    Project     = var.project_name
  })
}

#--------------------------------------------------------------
# Data Sources
#--------------------------------------------------------------

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
