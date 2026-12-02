# ===========================================================================
# ACT 9 (config) — Internal PKI walkthrough, Vault UI only
#
# Ported from the DDR "Vault - PKI Secrets Engine" demo, but built on Act 4's
# existing root -> intermediate hierarchy instead of a second CA pair, so the
# walkthrough shows the same CA that Acts 3-5 and 10 issue from.
#
# Demo flow (UI): root mount -> Issuers (rotate / sign intermediate menu) ->
# intermediate mount -> Roles -> Generate Certificate on the <customer>.local
# role asking for a year (capped at 30 days) -> same role, a name outside its
# domain (refused) -> Configuration > Global URLs (CRL/OCSP) -> revoke.
# ===========================================================================

locals {
  act9 = var.enable_pki_tour

  pki_tour_roles = length(var.pki_tour_roles) > 0 ? var.pki_tour_roles : {
    "web-servers-example-com" = {
      allowed_domains = ["example.com"]
      max_ttl         = "2160h" # 90 days
    }
    "web-servers-${var.customer_name}-local" = {
      allowed_domains = ["${var.customer_name}.local"]
      max_ttl         = "720h" # 30 days
    }
  }
}

# ── Walkthrough roles on the Act 4 intermediate ──────────────────────────────
resource "vault_pki_secret_backend_role" "tour" {
  for_each   = local.act9 ? local.pki_tour_roles : {}
  depends_on = [vault_pki_secret_backend_intermediate_set_signed.int_set]

  backend          = vault_mount.pki_int.path
  name             = each.key
  allowed_domains  = each.value.allowed_domains
  allow_subdomains = true
  max_ttl          = each.value.max_ttl
  key_type         = "rsa"
  key_bits         = 2048
  server_flag      = true
  client_flag      = false
  organization     = ["${title(var.customer_name)} Demo"]
}

# ── Revocation: CRLs rebuild themselves, with delta CRLs every 5 minutes ──────
resource "vault_pki_secret_backend_crl_config" "root" {
  count = local.act9 ? 1 : 0

  backend                   = vault_mount.pki_root.path
  expiry                    = "72h"
  disable                   = false
  auto_rebuild              = true
  auto_rebuild_grace_period = "12h"
  enable_delta              = true
  delta_rebuild_interval    = "5m"
}

resource "vault_pki_secret_backend_crl_config" "int" {
  count = local.act9 ? 1 : 0

  backend                   = vault_mount.pki_int.path
  expiry                    = "72h"
  disable                   = false
  auto_rebuild              = true
  auto_rebuild_grace_period = "12h"
  enable_delta              = true
  delta_rebuild_interval    = "5m"
}

# ── Auto-tidy: clear expired certs from storage and the CRL every 12 hours ───
# Also keeps Act 10's 30-second certificates from piling up (though that role
# uses no_store anyway).
resource "vault_generic_endpoint" "int_auto_tidy" {
  count = (local.act9 || var.enable_cert_fleet) ? 1 : 0

  path                 = "${vault_mount.pki_int.path}/config/auto-tidy"
  ignore_absent_fields = true
  disable_delete       = true
  data_json = jsonencode({
    enabled                               = true
    interval_duration                     = 43200
    tidy_cert_store                       = true
    tidy_revoked_certs                    = true
    tidy_revoked_cert_issuer_associations = true
    safety_buffer                         = 259200
    maintain_stored_certificate_counts    = false
  })
  write_fields = ["enabled", "interval_duration", "tidy_cert_store", "tidy_revoked_certs"]
}
