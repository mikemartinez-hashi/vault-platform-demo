# ===========================================================================
# ACT 10 (config) — Self-renewing certificate fleet
#
# Ported from the DDR "Vault - Auto Renewed Certs" demo. The story:
#   1. Every VM in the fleet logs in to Vault with its AWS IAM identity -
#      no password, token or AppRole secret on the box ("secret zero" solved).
#   2. All VMs share one Vault entity (my app), aliased to that IAM role.
#   3. Permission to issue certs lives on an identity GROUP, not on the auth
#      role. The group starts EMPTY, so the fleet comes up with no certificates.
#   4. Live in the UI: add the entity to the group -> every VM gets its own
#      cert and Vault Agent renews it every few seconds. Remove it -> renewals
#      stop and every cert expires within fleet_cert_ttl.
#
# The group uses external_member_entity_ids so Terraform never fights the
# membership change you make live in the UI.
# ===========================================================================

locals {
  act10           = var.enable_cert_fleet
  fleet_name      = "fleet-app-${var.customer_name}"
  fleet_pki_role  = "fleet-${var.customer_name}"
  fleet_aws_mount = "aws_${var.customer_name}"
}

# ── Leaf role on the Act 4 intermediate ──────────────────────────────────────
resource "vault_pki_secret_backend_role" "fleet" {
  count      = local.act10 ? 1 : 0
  depends_on = [vault_pki_secret_backend_intermediate_set_signed.int_set]

  backend          = vault_mount.pki_int.path
  name             = local.fleet_pki_role
  allowed_domains  = ["ec2.internal", "${var.aws_region}.compute.internal"]
  allow_subdomains = true
  allow_ip_sans    = false
  ttl              = var.fleet_cert_ttl
  max_ttl          = "720h"
  key_type         = "ec"
  key_bits         = 256
  server_flag      = true
  client_flag      = false
  generate_lease   = false
  no_store         = true # a 30s cert every few seconds per VM - don't keep them
}

# ── What the group grants: issue from that one role, nothing else ────────────
resource "vault_policy" "fleet" {
  count = local.act10 ? 1 : 0
  name  = local.fleet_name

  policy = <<-EOT
    # Issue a TLS certificate for this app's VMs
    path "${vault_mount.pki_int.path}/issue/${local.fleet_pki_role}" {
      capabilities = ["create", "update"]
    }
    # Or have a CSR signed by the same role
    path "${vault_mount.pki_int.path}/sign/${local.fleet_pki_role}" {
      capabilities = ["create", "update"]
    }
  EOT
}

# ── AWS IAM auth: the VM's instance profile IS its Vault identity ────────────
resource "vault_auth_backend" "aws" {
  count       = local.act10 ? 1 : 0
  type        = "aws"
  path        = local.fleet_aws_mount
  description = "Act 10 - EC2 fleet logs in with its IAM instance profile"
}

resource "vault_aws_auth_backend_role" "fleet" {
  count = local.act10 ? 1 : 0

  backend                  = vault_auth_backend.aws[0].path
  role                     = local.fleet_name
  auth_type                = "iam"
  bound_iam_principal_arns = [aws_iam_role.fleet[0].arn]
  resolve_aws_unique_ids   = false # no AWS creds needed on the Vault side
  token_ttl                = 43200
  token_max_ttl            = 86400
  # Deliberately NO token_policies: the permission arrives via the group.
}

# ── One entity for the app, aliased to the AWS auth role ─────────────────────
resource "vault_identity_entity" "fleet" {
  count = local.act10 ? 1 : 0
  name  = local.fleet_name
}

resource "vault_identity_entity_alias" "fleet" {
  count = local.act10 ? 1 : 0

  # With the default iam_alias ("role_id"), every VM's login maps to an alias
  # named after the auth role's role_id, so all VMs resolve to this one entity.
  name           = vault_aws_auth_backend_role.fleet[0].role_id
  mount_accessor = vault_auth_backend.aws[0].accessor
  canonical_id   = vault_identity_entity.fleet[0].id
}

# ── The switch: an internal group that carries the policy, starting EMPTY ────
resource "vault_identity_group" "fleet" {
  count = local.act10 ? 1 : 0

  name                       = local.fleet_name
  type                       = "internal"
  policies                   = [vault_policy.fleet[0].name]
  external_member_entity_ids = true # membership is changed live in the UI
  external_member_group_ids  = true
}
