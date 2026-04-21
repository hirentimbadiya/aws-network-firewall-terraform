# AWS Network Firewall Egress Filtering with Terraform

This repository deploys a multi-AZ AWS Network Firewall setup that filters outbound traffic by domain while preserving observability through CloudWatch logs and VPC Flow Logs.

It is a strong portfolio project because it shows more than raw Terraform syntax:

- VPC design with separate public, private, and firewall subnets
- AWS Network Firewall policy design with strict rule ordering
- Domain-based egress control using `HTTP_HOST` and `TLS_SNI`
- Route table orchestration for firewall insertion
- Logging and rollout strategy for moving from monitor mode to enforced mode

## Architecture

![AWS Network Firewall architecture](nfw-diagram.png)

**Egress path**

```text
Private Subnet -> NAT Gateway -> Public Route Table -> Firewall Endpoint -> Internet Gateway -> Internet
```

**Ingress path**

```text
Internet -> Internet Gateway -> IGW Route Table -> Firewall Endpoint -> Public Subnet
```

## Highlights

- Multi-AZ firewall subnets with one firewall endpoint per availability zone
- Domain allowlist rule group for outbound HTTP and HTTPS traffic
- Additional stateful rules for internal traffic, DNS, SSH, and ICMP
- CloudWatch log groups for firewall alert and flow logs
- VPC Flow Logs for traffic visibility outside the firewall engine
- CI workflow that runs `terraform fmt`, `terraform init -backend=false`, and `terraform validate`

## Repository Layout

```text
.
├── .github/workflows/terraform.yml
├── LICENSE
├── README.md
├── nfw-diagram.png
└── terraform
    ├── main.tf
    ├── network-firewall.tf
    ├── outputs.tf
    ├── terraform.tfvars.example
    ├── variables.tf
    └── vpc.tf
```

The current folder structure is already appropriate for GitHub. This project is small and focused, so keeping the Terraform code in a single `terraform/` directory is cleaner than splitting it into extra folders just for appearance.

## Quick Start

### Prerequisites

- Terraform `>= 1.0`
- AWS CLI credentials with permissions for VPC, CloudWatch, IAM, and AWS Network Firewall
- An AWS region that supports AWS Network Firewall

### Deploy

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
```

Deployment typically takes 10-15 minutes.

## Key Configuration

| Variable | Description | Default |
|----------|-------------|---------|
| `project_name` | Resource name prefix | `project` |
| `environment` | Environment label | `dev` |
| `aws_region` | AWS region | `us-east-1` |
| `vpc_cidr` | VPC CIDR block | `10.100.0.0/16` |
| `enable_firewall` | Deploy AWS Network Firewall | `true` |
| `enable_strict_mode` | Drop unmatched traffic | `false` |
| `allowed_domains` | Allowed outbound domains | See `variables.tf` |

Example `terraform.tfvars` customization:

```hcl
project_name = "myapp"
environment  = "dev"
aws_region   = "us-east-1"

vpc_cidr = "10.100.0.0/16"

public_subnet_cidrs = [
  "10.100.1.0/24",
  "10.100.2.0/24",
  "10.100.3.0/24"
]

private_subnet_cidrs = [
  "10.100.64.0/24",
  "10.100.65.0/24",
  "10.100.66.0/24"
]

firewall_subnet_cidrs = [
  "10.100.200.0/28",
  "10.100.200.16/28",
  "10.100.200.32/28"
]

allowed_domains = [
  ".amazonaws.com",
  "pypi.org",
  "registry.npmjs.org",
  "api.stripe.com",
  "api.twilio.com",
]
```

Domains prefixed with `.` match subdomains.

## Firewall Rule Design

### Rule Group 1: Domain Allowlist

- Type: `ALLOWLIST`
- Target types: `HTTP_HOST`, `TLS_SNI`
- Purpose: permit outbound traffic only to explicitly allowed domains

### Rule Group 2: Internal and Essential Traffic

| SID | Purpose | Protocol | Port |
|-----|---------|----------|------|
| 1 | Internal VPC traffic | IP | ANY |
| 2 | Inbound TCP traffic with established flow | TCP | ANY |
| 3 | Outbound SSH | TCP | 22 |
| 4 | DNS | UDP | 53 |
| 5 | DNS | TCP | 53 |
| 6 | ICMP | ICMP | ANY |

### Rollout Strategy

1. Deploy with `enable_strict_mode = false`
2. Review firewall logs for legitimate traffic
3. Expand `allowed_domains` as needed
4. Enable `enable_strict_mode = true`
5. Re-apply once the allowlist is complete

## Validation

The configuration was checked locally with:

```bash
terraform fmt -check -recursive
terraform validate
```

Tested with Terraform `v1.13.2`.

## Monitoring

Stream firewall logs:

```bash
aws logs tail /aws/networkfirewall/<project>-<env>-network-firewall --follow
```

Search for blocked traffic:

```bash
aws logs filter-log-events \
  --log-group-name /aws/networkfirewall/<project>-<env>-network-firewall \
  --filter-pattern "blocked"
```

## Outputs

- `vpc_id`
- `public_subnet_ids`
- `private_subnet_ids`
- `firewall_id`
- `firewall_endpoints`
- `nat_gateway_ip`

## Production Notes

- This example uses a single NAT Gateway for simplicity and lower demo cost. For production-grade high availability, use one NAT Gateway per AZ and route each private subnet to its local NAT.
- The default availability zones target `us-east-1`. Override them if you deploy in another region.
- Start in monitor mode before enabling strict drops. That operating model is more convincing to recruiters than claiming everything is safe by default.

## Cleanup

```bash
terraform destroy
```

If `delete_protection = true`, disable it first and run `terraform apply` before destroying the stack.

## License

MIT. See [LICENSE](LICENSE).
