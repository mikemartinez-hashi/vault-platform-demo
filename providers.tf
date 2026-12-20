# =============================================================================
# Vault Platform Demo — one HCP Terraform workspace, one apply.
#
# Stands up, against an HCP Vault cluster + AWS account, a single coherent
# "Vault platform" story in up to ten acts:
#
#   Act 1  KV secrets            (vault-kv.tf)
#   Act 2  Dynamic DB secrets    (vault-db.tf  -> RDS Postgres)
#   Act 3  GitHub Actions + KV   (vault-ci.tf  + .github/workflows, no infra)
#   Act 4  PKI + Vault Agent     (vault-pki.tf + ec2-mysql-agent.tf, Windows MariaDB)
#   Act 5  PKI, agentless        (vault-pki-agentless.tf + ec2-web-agentless.tf,
#                                 Ubuntu/nginx, systemd timer + curl)
#   Act 6  Public CA (optional)  (vault-pki-external-ca.tf, enable_public_ca)
#   Act 7  SSH CA                (vault-ssh-ca.tf + ec2-ssh-ca.tf, enable_ssh_ca)
#   Act 8  AD password rotation  (vault-ldap.tf + ec2-ldap-ad.tf, enable_ldap, off by default)
#   Act 9  PKI walkthrough (UI)  (vault-pki-tour.tf, enable_pki_tour, Vault config only)
#   Act 10 Self-renewing fleet   (vault-cert-fleet.tf + ec2-cert-fleet.tf, enable_cert_fleet,
#                                 off by default: ASG + ALB, Vault Agent with AWS IAM auth)
#   Act 11 Namespaces            (vault-namespaces.tf, enable_namespaces, off by default,
#                                 Vault config only: one child namespace per team)
#
# customer_name is the single customization knob — it prefixes/suffixes every
# Vault mount, policy, role, and AWS resource so the same demo re-skins per
# account (e.g. customer_name = "advent" -> pki_int_advent, advent-kv, ...).
#
# Provider auth (set as workspace ENVIRONMENT variables, not tfvars):
#   AWS:   AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY  (or a dynamic provider cred)
#   Vault: VAULT_ADDR, VAULT_TOKEN, VAULT_NAMESPACE   (namespace usually "admin")
#
# There is intentionally NO `provider "vault"` block — the vault provider reads
# the environment, exactly like the original vault-simple-demo. var.vault_addr is
# still needed to build PKI URLs and the Vault Agent config (values baked into
# templates), but it is NOT used for authentication.
# =============================================================================

terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.11"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "~> 4.2"
    }
  }
}

provider "aws" {
  region = var.aws_region
}
