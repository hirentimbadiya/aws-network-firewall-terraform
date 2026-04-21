#--------------------------------------------------------------
# VPC
#--------------------------------------------------------------

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${local.name_prefix}-vpc"
  }
}

#--------------------------------------------------------------
# Internet Gateway
#--------------------------------------------------------------

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-igw"
  }
}

#--------------------------------------------------------------
# Firewall Subnets (for Network Firewall endpoints)
#--------------------------------------------------------------

resource "aws_subnet" "firewall" {
  count = var.enable_firewall ? length(var.availability_zones) : 0

  vpc_id            = aws_vpc.main.id
  cidr_block        = var.firewall_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "${local.name_prefix}-firewall-subnet-${var.availability_zones[count.index]}"
    Type = "firewall"
  }
}

#--------------------------------------------------------------
# Public Subnets
#--------------------------------------------------------------

resource "aws_subnet" "public" {
  count = length(var.availability_zones)

  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = false

  tags = {
    Name = "${local.name_prefix}-public-subnet-${var.availability_zones[count.index]}"
    Type = "public"
  }
}

#--------------------------------------------------------------
# Private Subnets
#--------------------------------------------------------------

resource "aws_subnet" "private" {
  count = length(var.availability_zones)

  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "${local.name_prefix}-private-subnet-${var.availability_zones[count.index]}"
    Type = "private"
  }
}

#--------------------------------------------------------------
# Elastic IP for NAT Gateway
#--------------------------------------------------------------

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "${local.name_prefix}-nat-eip"
  }

  depends_on = [aws_internet_gateway.main]
}

#--------------------------------------------------------------
# NAT Gateway (in first public subnet)
#--------------------------------------------------------------

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id

  tags = {
    Name = "${local.name_prefix}-nat"
  }

  depends_on = [aws_internet_gateway.main]
}

#--------------------------------------------------------------
# Route Tables
#--------------------------------------------------------------

# Firewall Route Table - routes to IGW
resource "aws_route_table" "firewall" {
  count = var.enable_firewall ? 1 : 0

  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-firewall-rt"
  }
}

resource "aws_route" "firewall_to_igw" {
  count = var.enable_firewall ? 1 : 0

  route_table_id         = aws_route_table.firewall[0].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route_table_association" "firewall" {
  count = var.enable_firewall ? length(var.availability_zones) : 0

  subnet_id      = aws_subnet.firewall[count.index].id
  route_table_id = aws_route_table.firewall[0].id
}

# Public Route Tables (one per AZ when firewall is enabled)
resource "aws_route_table" "public" {
  count = var.enable_firewall ? length(var.availability_zones) : 1

  vpc_id = aws_vpc.main.id

  tags = {
    Name = var.enable_firewall ? "${local.name_prefix}-public-rt-${var.availability_zones[count.index]}" : "${local.name_prefix}-public-rt"
  }
}

# When firewall is DISABLED: public subnets route directly to IGW
resource "aws_route" "public_to_igw" {
  count = var.enable_firewall ? 0 : 1

  route_table_id         = aws_route_table.public[0].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

# When firewall is ENABLED: public subnets route to firewall endpoints
resource "aws_route" "public_to_firewall" {
  count = var.enable_firewall ? length(var.availability_zones) : 0

  route_table_id         = aws_route_table.public[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  vpc_endpoint_id        = local.firewall_endpoints[var.availability_zones[count.index]]

  depends_on = [aws_networkfirewall_firewall.main]
}

resource "aws_route_table_association" "public" {
  count = length(var.availability_zones)

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = var.enable_firewall ? aws_route_table.public[count.index].id : aws_route_table.public[0].id
}

# Private Route Table - routes to NAT Gateway
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-private-rt"
  }
}

resource "aws_route" "private_to_nat" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main.id
}

resource "aws_route_table_association" "private" {
  count = length(var.availability_zones)

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# IGW Route Table - for ingress traffic inspection
resource "aws_route_table" "igw" {
  count = var.enable_firewall ? 1 : 0

  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-igw-rt"
  }
}

# Route ingress traffic to firewall endpoints based on destination subnet
resource "aws_route" "igw_to_firewall" {
  count = var.enable_firewall ? length(var.availability_zones) : 0

  route_table_id         = aws_route_table.igw[0].id
  destination_cidr_block = var.public_subnet_cidrs[count.index]
  vpc_endpoint_id        = local.firewall_endpoints[var.availability_zones[count.index]]

  depends_on = [aws_networkfirewall_firewall.main]
}

resource "aws_route_table_association" "igw" {
  count = var.enable_firewall ? 1 : 0

  gateway_id     = aws_internet_gateway.main.id
  route_table_id = aws_route_table.igw[0].id
}

#--------------------------------------------------------------
# VPC Flow Logs (Optional but recommended)
#--------------------------------------------------------------

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${local.name_prefix}-flow-logs"
  retention_in_days = var.log_retention_days

  tags = {
    Name = "${local.name_prefix}-vpc-flow-logs"
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name = "${local.name_prefix}-vpc-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "vpc-flow-logs.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "${local.name_prefix}-vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents",
        "logs:DescribeLogGroups",
        "logs:DescribeLogStreams"
      ]
      Resource = "*"
    }]
  })
}

resource "aws_flow_log" "main" {
  vpc_id                   = aws_vpc.main.id
  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.vpc_flow_logs.arn
  iam_role_arn             = aws_iam_role.vpc_flow_logs.arn
  max_aggregation_interval = 60

  tags = {
    Name = "${local.name_prefix}-vpc-flow-log"
  }
}
