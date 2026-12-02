# Central naming — everything derives from customer_name so the demo re-skins
# per account with a single variable.
locals {
  name_prefix = "${var.customer_name}-vault-demo" # AWS resource prefix
  kv_mount    = "${var.customer_name}-kv"         # Act 1 KV mount
  app_policy  = "${var.customer_name}-app"        # Act 1 least-priv policy
  db_role     = "${var.customer_name}-role"       # Act 2 dynamic DB role

  # Act 3 — GitHub Actions. The workflow YAML stays customer-agnostic by reading
  # these paths from GitHub *repo variables* (Terraform outputs the exact values).
  # The pipeline reads the SAME secret Act 1 stores (kv mount, app/config), so
  # editing it live in Act 1 is what the next pipeline run picks up.
  ci_kv_path      = "app/config"
  ci_jwt_role     = "github-actions-${var.customer_name}"
  ci_jwt_audience = "https://github.com/${var.github_owner}"
  ci_kv_policy    = "${var.customer_name}-ci-kv"
  ci_pki_policy   = "${var.customer_name}-ci-pki"
  ci_pki_role     = "github-actions"

  # Act 4 — PKI hierarchy + Vault Agent.
  pki_root_mount = "pki_${var.customer_name}"
  pki_int_mount  = "pki_int_${var.customer_name}"
  # AIA / CRL / OCSP URLs baked into every cert must include the namespace on
  # HCP Vault (/v1/admin/<mount>/...), or they return 403.
  vault_ns_prefix = trim(var.vault_namespace, "/") == "" ? "" : "${trim(var.vault_namespace, "/")}/"
  mysql_pki_role  = "mysql-role-${var.customer_name}"
  mysql_approle   = "mysql-vault-agent"
  mysql_policy    = "pki-mysql-${var.customer_name}"

  # Act 5 — same intermediate CA, no agent. A separate PKI role, policy and
  # AppRole so the agentless host's blast radius is independent of Act 4's.
  web_pki_role = "web-role-${var.customer_name}"
  # Public EC2 DNS suffix, so the Act 5 cert can carry the instance's real
  # hostname as a SAN (us-east-1 is the odd one out: compute-1.amazonaws.com).
  ec2_public_dns_domain = var.aws_region == "us-east-1" ? "compute-1.amazonaws.com" : "${var.aws_region}.compute.amazonaws.com"
  web_approle           = "web-agentless"
  web_policy            = "pki-web-agentless-${var.customer_name}"

  # Act 6 — public CA via pki-external-ca. Inert unless enable_public_ca.
  pki_ext_mount     = "pki_ext_${var.customer_name}"
  acme_account_name = "${var.customer_name}-acme"
  dns_provider_name = "${var.customer_name}-route53"
  pub_pki_role      = "public-web-${var.customer_name}"
  pub_approle       = "web-public-ca"
  pub_policy        = "pki-public-${var.customer_name}"

  # Act 7 — SSH CA. Inert unless enable_ssh_ca.
  act7       = var.enable_ssh_ca
  ssh_mount  = "ssh_${var.customer_name}"
  ssh_role   = "technician-${var.customer_name}"
  ssh_policy = "ssh-signer-${var.customer_name}"

  # Act 8 — LDAP/AD password rotation. Inert unless enable_ldap.
  act8                 = var.enable_ldap
  ldap_mount           = "ldap_${var.customer_name}"
  ldap_consumer_policy = "ldap-consumer-${var.customer_name}"
  ldap_operator_policy = "ldap-operator-${var.customer_name}"
  ldap_base_dn         = join(",", [for part in split(".", var.ldap_domain) : "dc=${part}"])
  ldap_cidrs           = coalesce(var.ldap_allowed_cidrs, var.db_allowed_cidrs)

  common_tags = {
    Environment = var.environment
    Owner       = var.owner
    Customer    = var.customer_name
    ManagedBy   = "terraform"
    Demo        = "vault-platform-demo"
  }
}

# Ubuntu 24.04 base AMI, shared by Act 5 (nginx) and Act 7 (SSH CA target).
data "aws_ami" "ubuntu_2404" {
  for_each = toset(["amd64"])
  filter {
    name   = "name"
    values = [format("hc-base-ubuntu-2404-%s-*", each.value)]
  }
  filter {
    name   = "state"
    values = ["available"]
  }
  most_recent = true
  owners      = ["888995627335"] # ami-prod account
}

# Shared AWS networking + SSM plumbing (used by both EC2 instances).
data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# IAM role so both instances are reachable via SSM Session Manager (no SSH/RDP
# ports opened for management).
resource "aws_iam_role" "ssm" {
  name = "${local.name_prefix}-ssm"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm" {
  name = "${local.name_prefix}-ssm"
  role = aws_iam_role.ssm.name
}
