#--------------------------------------------------------------
# AWS Network Firewall
#
# This configuration creates a Network Firewall with:
# - Domain-based egress filtering (allowlist)
# - Internal VPC traffic rules
# - DNS, SSH, and ICMP allowances
# - CloudWatch logging for alerts and flow data
#--------------------------------------------------------------

#--------------------------------------------------------------
# Local Values for Firewall
#--------------------------------------------------------------

locals {
  firewall_name = "${local.name_prefix}-network-firewall"

  # Extract firewall endpoint IDs per AZ
  firewall_endpoints = var.enable_firewall ? {
    for state in aws_networkfirewall_firewall.main[0].firewall_status[0].sync_states :
    state.availability_zone => state.attachment[0].endpoint_id
  } : {}
}

#--------------------------------------------------------------
# Network Firewall
#--------------------------------------------------------------

resource "aws_networkfirewall_firewall" "main" {
  count = var.enable_firewall ? 1 : 0

  name                = local.firewall_name
  firewall_policy_arn = aws_networkfirewall_firewall_policy.main[0].arn
  vpc_id              = aws_vpc.main.id

  delete_protection                 = var.delete_protection
  subnet_change_protection          = false
  firewall_policy_change_protection = false

  # Deploy firewall endpoints in each firewall subnet
  dynamic "subnet_mapping" {
    for_each = aws_subnet.firewall
    content {
      subnet_id = subnet_mapping.value.id
    }
  }

  tags = {
    Name = local.firewall_name
  }
}

#--------------------------------------------------------------
# Firewall Policy
#--------------------------------------------------------------

resource "aws_networkfirewall_firewall_policy" "main" {
  count = var.enable_firewall ? 1 : 0

  name = "${local.firewall_name}-policy"

  firewall_policy {
    # Forward all traffic to stateful engine for inspection
    stateless_default_actions          = ["aws:forward_to_sfe"]
    stateless_fragment_default_actions = ["aws:forward_to_sfe"]

    # Stateful rule group references (processed in priority order)
    stateful_rule_group_reference {
      priority     = 1
      resource_arn = aws_networkfirewall_rule_group.egress_allow[0].arn
    }

    stateful_rule_group_reference {
      priority     = 2
      resource_arn = aws_networkfirewall_rule_group.internal_traffic[0].arn
    }

    # Default action for traffic not matching any rule
    stateful_default_actions = var.enable_strict_mode ? [
      "aws:alert_established",
      "aws:drop_established"
    ] : ["aws:alert_established"]

    stateful_engine_options {
      rule_order              = "STRICT_ORDER"
      stream_exception_policy = "REJECT"
    }
  }

  tags = {
    Name = "${local.firewall_name}-policy"
  }
}

#--------------------------------------------------------------
# Rule Group 1: Egress Domain Allowlist
#
# This rule group allows outbound HTTP/HTTPS traffic only to
# domains in the allowlist. All other egress is blocked.
#--------------------------------------------------------------

resource "aws_networkfirewall_rule_group" "egress_allow" {
  count = var.enable_firewall ? 1 : 0

  capacity = 500
  name     = "${local.firewall_name}-egress-allow"
  type     = "STATEFUL"

  rule_group {
    stateful_rule_options {
      rule_order = "STRICT_ORDER"
    }

    rule_variables {
      ip_sets {
        key = "HOME_NET"
        ip_set {
          definition = [var.vpc_cidr]
        }
      }
    }

    rules_source {
      rules_source_list {
        generated_rules_type = "ALLOWLIST"
        target_types         = ["HTTP_HOST", "TLS_SNI"]
        targets              = var.allowed_domains
      }
    }
  }

  tags = {
    Name = "${local.firewall_name}-egress-allow"
  }
}

#--------------------------------------------------------------
# Rule Group 2: Internal Traffic & Essential Services
#
# This rule group allows:
# - All internal VPC traffic
# - Inbound connections (for ALB, etc.)
# - DNS queries (UDP/TCP port 53)
# - SSH connections (port 22)
# - ICMP (ping)
#--------------------------------------------------------------

resource "aws_networkfirewall_rule_group" "internal_traffic" {
  count = var.enable_firewall ? 1 : 0

  capacity = 100
  name     = "${local.firewall_name}-internal-traffic"
  type     = "STATEFUL"

  rule_group {
    stateful_rule_options {
      rule_order = "STRICT_ORDER"
    }

    rule_variables {
      ip_sets {
        key = "HOME_NET"
        ip_set {
          definition = [var.vpc_cidr]
        }
      }
    }

    rules_source {
      #----------------------------------------------------------------
      # Rule 1 (SID:1): Allow all internal VPC traffic
      #
      # This allows any protocol between resources within the VPC.
      # Essential for service-to-service communication.
      # No alert - internal traffic is too noisy to log.
      #----------------------------------------------------------------
      stateful_rule {
        action = "PASS"
        header {
          destination      = "$HOME_NET"
          destination_port = "ANY"
          direction        = "FORWARD"
          protocol         = "IP"
          source           = "$HOME_NET"
          source_port      = "ANY"
        }
        rule_option {
          keyword  = "sid"
          settings = ["1"]
        }
        rule_option {
          keyword  = "msg"
          settings = ["\"Allow internal VPC traffic\""]
        }
      }

      #----------------------------------------------------------------
      # Rule 2 (SID:2): Allow inbound TCP traffic
      #
      # Allows external clients to connect to services in the VPC
      # (ALB, web servers, APIs). Only established connections are
      # allowed - this means return traffic for connections initiated
      # FROM the VPC to external services.
      #
      # Alert enabled - logs all inbound connections for audit trail.
      #----------------------------------------------------------------
      stateful_rule {
        action = "PASS"
        header {
          destination      = "$HOME_NET"
          destination_port = "ANY"
          direction        = "FORWARD"
          protocol         = "TCP"
          source           = "ANY"
          source_port      = "ANY"
        }
        rule_option {
          keyword  = "sid"
          settings = ["2"]
        }
        rule_option {
          keyword  = "msg"
          settings = ["\"Allow public ingress TCP traffic\""]
        }
        rule_option {
          keyword  = "flow"
          settings = ["to_server", "established"]
        }
        rule_option {
          keyword  = "alert"
          settings = []
        }
      }

      #----------------------------------------------------------------
      # Rule 3 (SID:3): Allow SSH outbound
      #
      # Allows SSH connections from VPC resources to external hosts.
      # Useful for Git operations, remote server management, etc.
      #
      # Alert enabled - SSH outbound is security-sensitive, log it.
      #----------------------------------------------------------------
      stateful_rule {
        action = "PASS"
        header {
          destination      = "ANY"
          destination_port = "22"
          direction        = "FORWARD"
          protocol         = "TCP"
          source           = "$HOME_NET"
          source_port      = "ANY"
        }
        rule_option {
          keyword  = "sid"
          settings = ["3"]
        }
        rule_option {
          keyword  = "msg"
          settings = ["\"Allow SSH outbound\""]
        }
        rule_option {
          keyword  = "flow"
          settings = ["established"]
        }
        rule_option {
          keyword  = "alert"
          settings = []
        }
      }

      #----------------------------------------------------------------
      # Rule 4 (SID:4): Allow DNS over UDP
      #
      # Essential for hostname resolution. Without this, nothing works.
      # UDP port 53 is the standard DNS protocol.
      #
      # No alert - DNS is extremely high volume, would flood logs.
      #----------------------------------------------------------------
      stateful_rule {
        action = "PASS"
        header {
          destination      = "ANY"
          destination_port = "53"
          direction        = "FORWARD"
          protocol         = "UDP"
          source           = "$HOME_NET"
          source_port      = "ANY"
        }
        rule_option {
          keyword  = "sid"
          settings = ["4"]
        }
        rule_option {
          keyword  = "msg"
          settings = ["\"Allow DNS UDP\""]
        }
      }

      #----------------------------------------------------------------
      # Rule 5 (SID:5): Allow DNS over TCP
      #
      # DNS can fall back to TCP for large responses (>512 bytes)
      # or zone transfers. Less common but necessary.
      #
      # No alert - same reason as UDP DNS.
      #----------------------------------------------------------------
      stateful_rule {
        action = "PASS"
        header {
          destination      = "ANY"
          destination_port = "53"
          direction        = "FORWARD"
          protocol         = "TCP"
          source           = "$HOME_NET"
          source_port      = "ANY"
        }
        rule_option {
          keyword  = "sid"
          settings = ["5"]
        }
        rule_option {
          keyword  = "msg"
          settings = ["\"Allow DNS TCP\""]
        }
      }

      #----------------------------------------------------------------
      # Rule 6 (SID:6): Allow ICMP (ping, traceroute)
      #
      # Useful for network debugging and health checks.
      # Allows ping from VPC to any destination.
      #
      # Alert enabled - ICMP can be used for reconnaissance,
      # good to have visibility.
      #----------------------------------------------------------------
      stateful_rule {
        action = "PASS"
        header {
          destination      = "ANY"
          destination_port = "ANY"
          direction        = "FORWARD"
          protocol         = "ICMP"
          source           = "$HOME_NET"
          source_port      = "ANY"
        }
        rule_option {
          keyword  = "sid"
          settings = ["6"]
        }
        rule_option {
          keyword  = "msg"
          settings = ["\"Allow ICMP outbound\""]
        }
        rule_option {
          keyword  = "alert"
          settings = []
        }
      }
    }
  }

  tags = {
    Name = "${local.firewall_name}-internal-traffic"
  }
}

#--------------------------------------------------------------
# Firewall Logging
#--------------------------------------------------------------

resource "aws_cloudwatch_log_group" "firewall" {
  count = var.enable_firewall && var.firewall_logging_enabled ? 1 : 0

  name              = "/aws/networkfirewall/${local.firewall_name}"
  retention_in_days = var.log_retention_days

  tags = {
    Name = "${local.firewall_name}-logs"
  }
}

resource "aws_networkfirewall_logging_configuration" "main" {
  count = var.enable_firewall && var.firewall_logging_enabled ? 1 : 0

  firewall_arn = aws_networkfirewall_firewall.main[0].arn

  logging_configuration {
    # Log alerts (blocked/flagged traffic)
    log_destination_config {
      log_destination = {
        logGroup = aws_cloudwatch_log_group.firewall[0].name
      }
      log_destination_type = "CloudWatchLogs"
      log_type             = "ALERT"
    }

    # Log all traffic flow (useful for debugging)
    log_destination_config {
      log_destination = {
        logGroup = aws_cloudwatch_log_group.firewall[0].name
      }
      log_destination_type = "CloudWatchLogs"
      log_type             = "FLOW"
    }
  }
}
