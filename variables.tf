# =============================================================================
# The one knob that customizes the whole demo
# =============================================================================
variable "customer_name" {
  description = <<-EOT
    Customer / account short name. Threaded through every Vault mount, policy,
    role, and AWS resource name so the demo re-skins per account
    (e.g. "advent" -> pki_int_advent, advent-kv, advent-vault-demo-...).
    Lowercase alphanumeric + dashes only.
  EOT
  type        = string
  # default     = "demo"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.customer_name))
    error_message = "customer_name must be lowercase alphanumeric with dashes only."
  }
}

# =============================================================================
# AWS / infra
# =============================================================================
variable "aws_region" {
  description = "AWS region for all demo infrastructure."
  type        = string
  # default     = "us-east-1"
}

variable "key_name" {
  description = "Existing EC2 key pair name (used by the CI web + Windows MariaDB instances)."
  type        = string
  default     = "linux-demo-kp"
}

variable "environment" {
  description = "Environment tag applied to AWS resources."
  type        = string
  default     = "Demo"
}

variable "owner" {
  description = "Owner tag applied to AWS resources."
  type        = string
  default     = "SE Team"
}

# =============================================================================
# Vault connection (NOT auth — auth comes from VAULT_TOKEN env var).
# For Vault Agent
# =============================================================================
variable "vault_addr" {
  description = "HCP Vault cluster address, e.g. https://<cluster>.hashicorp.cloud:8200"
  type        = string
  default     = "https://vault-demo-cluster-public-vault-b71960ee.491753e4.z1.hashicorp.cloud:8200"
}

variable "vault_namespace" {
  description = "Vault namespace (HCP Vault is usually 'admin')."
  type        = string
  default     = "admin"
}

variable "vault_version" {
  description = "Vault Agent version installed on the Windows MariaDB instance. Must match your HCP Vault server version (e.g. 1.21.3)."
  type        = string
  default     = "2.0.3"
}

# =============================================================================
# Act 1 — KV
# =============================================================================
variable "sample_api_key" {
  description = "Demo-only sample secret value stored in KV. Never pass real secrets via Terraform in production."
  type        = string
  default     = "demo-not-a-real-key-1234"
  # sensitive   = true
}

variable "demo_username" {
  description = "Username for the live least-privilege userpass demo login (Act 1)."
  type        = string
  default     = "appuser"
}

variable "demo_password" {
  description = <<-EOT
    Password for the live least-privilege userpass demo login (Act 1, user
    var.demo_username). REQUIRED - no default, so Terraform prompts for it on
    the CLI and HCP Terraform refuses to plan until the workspace variable is
    set. Use a throwaway value; it is never a real credential.
  EOT
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.demo_password) >= 12
    error_message = "demo_password must be at least 12 characters."
  }
}

# =============================================================================
# Act 2 — Dynamic DB secrets (RDS Postgres)
# =============================================================================
variable "db_allowed_cidrs" {
  description = <<-EOT
    CIDRs allowed to reach Postgres (5432). MUST include your HCP Vault cluster's
    egress IP (HCP portal > your Vault cluster) so Vault can create/drop dynamic
    users, plus your own IP for direct psql. Demo-only, never leave 0.0.0.0/0.
  EOT
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "postgres_version" {
  description = "Postgres major version for the RDS instance."
  type        = string
  default     = "16"
}

variable "db_name" {
  description = "Initial database name on the RDS instance."
  type        = string
  default     = "appdb"
}

variable "db_master_password" {
  description = <<-EOT
    Master password for the RDS Postgres instance, which Vault uses to manage
    dynamic credentials (Act 2). Leave null (the default) to have Terraform
    generate a 24-character random password - read it back with
    `terraform output -raw db_master_password`. Set it explicitly when you want
    to hand the same password to someone else, or paste it into a psql session
    without a terraform output round-trip.

    RDS rejects '/', '@', '"' and spaces in this field.
  EOT
  type        = string
  sensitive   = true
  default     = null

  validation {
    condition = var.db_master_password == null || (
      length(coalesce(var.db_master_password, "")) >= 8 &&
      length(coalesce(var.db_master_password, "")) <= 128 &&
      !can(regex("[/@\"[:space:]]", coalesce(var.db_master_password, "x")))
    )
    error_message = "db_master_password must be 8-128 characters and must not contain '/', '@', '\"' or whitespace (RDS restriction)."
  }
}

variable "db_master_username" {
  description = "RDS master username Vault uses to manage dynamic credentials."
  type        = string
  default     = "vaultadmin"
}

variable "db_cred_ttl_seconds" {
  description = "Default TTL for dynamic DB creds. 300 (5m) makes lease expiry demoable live and keeps teardown clean; raise to 3600 only if the demo runs long, and revoke live instead."
  type        = number
  default     = 300
}

variable "db_cred_max_ttl_seconds" {
  description = "Max TTL for dynamic DB creds."
  type        = number
  default     = 86400
}

# =============================================================================
# Act 3 — GitHub Actions (OIDC). No secrets: Vault binds the role to these claims.
# =============================================================================
variable "github_owner" {
  description = "GitHub user/org that owns the demo repo. Part of the claim Vault binds the CI role to."
  type        = string
  default     = "mikemartinez-hashi"
}

variable "github_repo" {
  description = "Repo name only. Vault only accepts OIDC tokens minted for <github_owner>/<github_repo>."
  type        = string
  default     = "vault-platform-demo"
}

variable "github_branch" {
  description = "Branch allowed to authenticate to Vault. Must match the branch the workflow runs on."
  type        = string
  default     = "main"
}

# =============================================================================
# Act 4 — PKI + Vault Agent (Windows MariaDB)
# =============================================================================
variable "pki_common_name" {
  description = "Common name Vault Agent requests for the MariaDB server certificate."
  type        = string
  default     = "mysql.demo.internal"
}

variable "pki_allowed_domains" {
  description = "Allowed domains for the MariaDB PKI role (comma-separated list turned into a set)."
  type        = list(string)
  default     = ["demo.internal", "db.internal"]
}

variable "server_cert_ttl" {
  description = "TTL for the MariaDB server certificate Vault Agent renders (short = visible rotation; e.g. 24h)."
  type        = string
  default     = "72h"
}

variable "mysql_instance_type" {
  description = "EC2 instance type for the Windows MariaDB instance."
  type        = string
  default     = "t3.medium"
}

variable "mysql_root_password" {
  description = <<-EOT
    Root password for MariaDB on the Windows instance (Act 4). REQUIRED - no
    default, so Terraform prompts for it on the CLI and HCP Terraform refuses to
    plan until the workspace variable is set. Demo-only, throwaway.

    Note: this value is baked into the instance user_data (and therefore into
    state) so the bootstrap can install MariaDB silently and run the FLUSH SSL
    reload hook. Treat the instance as disposable and destroy it after the demo.
  EOT
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.mysql_root_password) >= 12
    error_message = "mysql_root_password must be at least 12 characters."
  }
}

variable "mariadb_msi_url" {
  description = "Download URL for the MariaDB MSI installed on the Windows instance."
  type        = string
  default     = "https://downloads.mariadb.com/MariaDB/mariadb-11.4.4/winx64-packages/mariadb-11.4.4-winx64.msi"
}

# =============================================================================
# Act 5 — Agentless PKI rotation (Ubuntu + nginx, systemd timer + curl)
# =============================================================================
variable "agentless_web_instance_type" {
  description = "EC2 instance type for the agentless PKI rotation web server."
  type        = string
  default     = "t3.micro"
}

variable "agentless_common_name" {
  description = "Common name the rotation script requests for the nginx server certificate."
  type        = string
  default     = "web.demo.internal"
}

variable "agentless_allowed_domains" {
  description = "Allowed domains for the agentless nginx PKI role."
  type        = list(string)
  default     = ["demo.internal", "web.internal"]
}

variable "agentless_cert_ttl" {
  description = <<-EOT
    TTL requested for the nginx leaf cert. Very short on purpose so rotation
    is visible on a browser refresh - 30s with a 20s renewal threshold and a
    10s timer means a new serial roughly every 20 seconds. Must be <= the PKI
    role max_ttl. Use something like 1h / 2700 / 5min for a slower cadence.
  EOT
  type        = string
  default     = "30s"
}

variable "agentless_renew_threshold_seconds" {
  description = <<-EOT
    Re-issue once the current cert has less than this many seconds of life
    left. Real-world guidance is roughly a third to a half of the TTL; 20s
    against a 30s TTL is deliberately aggressive for demo visibility. Keep it
    above the timer interval so the cert never lapses between checks.
  EOT
  type        = number
  default     = 20
}

variable "agentless_rotate_interval" {
  description = "systemd timer interval (OnUnitActiveSec) for the rotation check, e.g. 10s or 5min."
  type        = string
  default     = "10s"
}

# =============================================================================
# Act 6 — Public CA via the pki-external-ca secrets engine (Vault Ent 2.0.0+)
#
# Everything here is inert until enable_public_ca = true, so the existing
# five-act demo applies unchanged if you leave it alone.
# =============================================================================
variable "enable_public_ca" {
  description = <<-EOT
    Turn on Act 6: a `pki-external-ca` mount that brokers ACME issuance from a
    real public CA, with Vault auto-fulfilling DNS-01 challenges via Route53.
    Requires public_ca_domain, route53_zone_id and acme_email to be set.
    Confirmed available on HCP Vault Dedicated (Vault 2.0.3+ent, 2026-09-09).
  EOT
  type        = bool
  default     = false
}

variable "public_ca_domain" {
  description = <<-EOT
    A domain you actually control, hosted in Route53 - e.g. "vault.example.com".
    ACME proves control of this name, so demo.internal and the EC2
    *.compute-1.amazonaws.com name will both fail. The Act 6 nginx vhost and
    the Route53 A record are both built from this.
  EOT
  type        = string
  default     = ""
}

variable "route53_zone_id" {
  description = "Route53 hosted zone ID containing public_ca_domain. Vault writes the DNS-01 TXT challenge records here."
  type        = string
  default     = ""
}

variable "acme_email" {
  description = "Contact email registered with the ACME account (required by the CA for expiry notices)."
  type        = string
  default     = ""
}

variable "acme_directory_url" {
  description = <<-EOT
    ACME directory URL. Defaults to Let's Encrypt STAGING on purpose.

    Production LE allows only 5 certificates per identical set of identifiers
    per 7 days (refilling one per 34 hours), which a rotating demo will exhaust.
    Staging has far higher limits but an untrusted chain, so you get the full
    workflow without a padlock. Switch to production only for a one-shot issue:
      https://acme-v02.api.letsencrypt.org/directory
  EOT
  type        = string
  default     = "https://acme-staging-v02.api.letsencrypt.org/directory"
}

variable "acme_eab_kid" {
  description = "External Account Binding key ID. Empty for Let's Encrypt; required by DigiCert / Sectigo / GlobalSign."
  type        = string
  default     = ""
  sensitive   = true
}

variable "acme_eab_key" {
  description = "External Account Binding key, urlbase64-encoded. Empty for Let's Encrypt."
  type        = string
  default     = ""
  sensitive   = true
}

variable "public_cert_check_interval" {
  description = <<-EOT
    systemd timer interval for the public-CA renewal check. Public CAs issue
    ~90-day certs, so this is a daily no-op check, NOT the fast loop Act 5
    uses. Do not shorten it - each real issuance burns CA rate limit.
  EOT
  type        = string
  default     = "24h"
}

variable "public_cert_renew_threshold_seconds" {
  description = "Re-order the public cert once it has less than this many seconds left. Default 30 days, the conventional threshold for a 90-day cert."
  type        = number
  default     = 2592000
}

# =============================================================================
# Act 7 — SSH certificate authority
# =============================================================================
variable "enable_ssh_ca" {
  description = "Turn on Act 7: Vault SSH CA + a key-less EC2 target that trusts it."
  type        = bool
  default     = true
}

variable "ssh_principal" {
  description = "Linux user the signed certificate is valid for on the target host."
  type        = string
  default     = "demo-tech"
}

variable "ssh_technician_username" {
  description = "Vault userpass identity that may sign SSH certs (password = demo_password)."
  type        = string
  default     = "technician"
}

variable "ssh_technician_cert_ttl" {
  description = "TTL for short-lived technician certs (connected fleet)."
  type        = string
  default     = "1h"
}

variable "ssh_device_cert_ttl" {
  description = "TTL for long-lived device certs (offline/dark fleet). 87600h = 10 years."
  type        = string
  default     = "87600h"
}

variable "ssh_allowed_cidrs" {
  description = "CIDRs allowed to reach the SSH CA target on port 22. Access still requires a Vault-signed cert; restrict to your IP anyway."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "ssh_ca_instance_type" {
  description = "EC2 instance type for the SSH CA target."
  type        = string
  default     = "t3.micro"
}

# =============================================================================
# Act 8 — LDAP / Active Directory password rotation (off by default)
# =============================================================================
variable "enable_ldap" {
  description = <<-EOT
    Turn on Act 8: a Windows AD domain controller and Vault's LDAP secrets
    engine rotating service-account passwords. Slow (~15 min bootstrap, t3.large)
    so it is off by default. Requires ldap_admin_password, and an allowed CIDR
    list that includes the HCP Vault egress IP (see ldap_allowed_cidrs).
  EOT
  type        = bool
  default     = false
}

variable "ldap_admin_password" {
  description = "AD Administrator password (also the Vault bind password). 12+ chars, must meet Windows complexity rules. Mark sensitive."
  type        = string
  sensitive   = true
  default     = null
}

variable "ldap_instance_type" {
  description = "EC2 type for the domain controller. t3.large (8 GiB) is the size the standalone demo was built and tested on. Smaller types (e.g. t3.medium, 4 GiB) may be needed if an org policy restricts instance types, but bootstrap may be slower or fail."
  type        = string
  default     = "t3.large"
}

variable "ldap_bootstrap_wait" {
  description = "How long Terraform waits after the DC launches before configuring Vault's LDAP engine (the bootstrap is three phases and two reboots). Raise it on smaller instance types."
  type        = string
  default     = "900s"
}

variable "ldap_domain" {
  description = "AD domain to create, e.g. example.com."
  type        = string
  default     = "example.com"
}

variable "ldap_organization" {
  description = "Organization display name for the directory."
  type        = string
  default     = "Example Organization"
}

variable "ldap_allowed_cidrs" {
  description = "CIDRs allowed to reach LDAP/LDAPS. Defaults to db_allowed_cidrs (which already needs the HCP Vault egress IP)."
  type        = list(string)
  default     = null
}

variable "ldap_static_roles" {
  description = "Vault static roles to create. The AD account is created by the bootstrap; the DN is derived from username + ldap_domain."
  type = map(object({
    username        = string
    rotation_period = number
  }))
  default = {
    "service-account-1" = {
      username        = "svc-app1"
      rotation_period = 120 # seconds; short so rotation is visible live
    }
    "service-account-2" = {
      username        = "svc-app2"
      rotation_period = 120
    }
  }
}

# =============================================================================
# Act 9 — Internal PKI walkthrough (Vault UI, no infrastructure)
# Ported from the DDR "Vault - PKI Secrets Engine" demo onto Act 4's existing
# root -> intermediate hierarchy: two domain-scoped roles with different max
# lifetimes, CRL auto-rebuild with delta CRLs, and auto-tidy.
# =============================================================================
variable "enable_pki_tour" {
  description = "Turn on Act 9: two walkthrough roles on the Act 4 intermediate, plus CRL auto-rebuild and auto-tidy on the PKI mounts. Vault config only, no AWS cost."
  type        = bool
  default     = true
}

variable "pki_tour_roles" {
  description = <<-EOT
    Walkthrough roles created on the Act 4 intermediate. The demo moment is to
    request a certificate with a TTL longer than max_ttl and show Vault capping
    it, then request a name outside allowed_domains and show it refused.
    Leave the map empty to use the defaults built from customer_name:
      web-servers-example-com           -> example.com,          max 90 days
      web-servers-<customer_name>-local -> <customer_name>.local, max 30 days
  EOT
  type = map(object({
    allowed_domains = list(string)
    max_ttl         = string
  }))
  default = {}
}

# =============================================================================
# Act 10 — Self-renewing certificate fleet (off by default: creates EC2 + ALB)
# Ported from the DDR "Vault - Auto Renewed Certs" demo. An Auto Scaling group
# of Ubuntu VMs, each running Vault Agent with AWS IAM auth (no secret zero),
# behind an ALB. The VMs only get certificates once you add the app's entity
# to its identity group, live, in the Vault UI; remove it and they expire.
# =============================================================================
variable "enable_cert_fleet" {
  description = "Turn on Act 10: EC2 Auto Scaling group + ALB + Vault AWS auth + identity group toggle. Creates billable AWS resources."
  type        = bool
  default     = false
}

variable "fleet_size" {
  description = "Number of VMs in the Act 10 fleet."
  type        = number
  default     = 3
}

variable "fleet_instance_type" {
  description = "EC2 instance type for the Act 10 fleet. If an AZ in your region rejects it, try t3.small."
  type        = string
  default     = "t3.micro"
}

variable "fleet_cert_ttl" {
  description = "Certificate lifetime for the fleet. 30s makes renewal and expiry visible live; never use this outside a demo."
  type        = string
  default     = "30s"
}

variable "fleet_allowed_cidrs" {
  description = "CIDRs allowed to reach the Act 10 app on the ALB (HTTP 80). The page shows certificate metadata only, but restrict to your IP anyway."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

# ── Act 11 — Namespaces ──────────────────────────────────────────────────────
variable "enable_namespaces" {
  description = "Turn on Act 11: one child namespace per team in namespace_teams, each with its own KV mount, policy and userpass user. Vault config only, no AWS cost. Needs Vault Enterprise or HCP Vault Dedicated."
  type        = bool
  default     = false
}

variable "namespace_teams" {
  description = "Teams that get a namespace in Act 11. Each becomes <customer_name>-<team> under the provider namespace (admin on HCP), with user <team>-user."
  type        = list(string)
  default     = ["dev", "cyber"]

  validation {
    condition     = length(var.namespace_teams) >= 2 && alltrue([for t in var.namespace_teams : can(regex("^[a-z0-9-]+$", t))])
    error_message = "namespace_teams needs at least two entries (the isolation moment needs a sibling), lowercase alphanumeric with dashes only."
  }
}
