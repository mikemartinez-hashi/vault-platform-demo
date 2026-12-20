# ===========================================================================
# ACT 11 (config) — Namespaces: a Vault per team, one cluster
#
# Creates one child namespace per entry in var.namespace_teams, under the
# provider's namespace (admin on HCP), named <customer_name>-<team>:
#   admin/<customer>-dev, admin/<customer>-cyber, ...
#
# Every namespace gets the SAME layout, on purpose, so the demo can show that
# identical paths don't collide and a token from one can't reach the other:
#   secret/        KV-v2 mount
#   secret/app/config   sample secret naming its owning team
#   team-admin     policy: full control of secret/, nothing else
#   userpass/      auth mount with user <team>-user (password = var.demo_password)
#
# Demo flow: admin token lists both namespaces -> log in to one as its team user
# -> read its secret -> try the sibling namespace with the same token (denied).
# Vault config only, no AWS cost. Needs Vault Enterprise or HCP Vault Dedicated.
# ===========================================================================

locals {
  act11 = var.enable_namespaces

  ns_teams = local.act11 ? {
    for t in var.namespace_teams : t => "${var.customer_name}-${t}"
  } : {}

  # Full path from the root, e.g. admin/<customer>-dev on HCP, for the CLI's
  # -namespace flag and the UI. Resources below use path_fq, which is relative
  # to the provider's namespace.
  ns_full = { for t, ns in local.ns_teams : t => "${local.vault_ns_prefix}${ns}" }
}

resource "vault_namespace" "team" {
  for_each = local.ns_teams
  path     = each.value
}

resource "vault_mount" "ns_kv" {
  for_each    = local.ns_teams
  namespace   = vault_namespace.team[each.key].path_fq
  path        = "secret"
  type        = "kv-v2"
  description = "KV-v2 for the ${each.key} team (Act 11)"
  options     = { version = "2" }
}

resource "vault_kv_secret_v2" "ns_sample" {
  for_each  = local.ns_teams
  namespace = vault_namespace.team[each.key].path_fq
  mount     = vault_mount.ns_kv[each.key].path
  name      = "app/config"

  data_json = jsonencode({
    owner   = each.key
    api_key = "${each.key}-not-a-real-key"
  })
}

resource "vault_policy" "ns_team_admin" {
  for_each  = local.ns_teams
  namespace = vault_namespace.team[each.key].path_fq
  name      = "team-admin"

  policy = <<-EOT
    # Full control of this team's KV mount. Paths are relative to the
    # namespace, so this grants nothing in any other namespace.
    path "${vault_mount.ns_kv[each.key].path}/*" {
      capabilities = ["create", "read", "update", "delete", "list"]
    }
  EOT
}

resource "vault_auth_backend" "ns_userpass" {
  for_each  = local.ns_teams
  namespace = vault_namespace.team[each.key].path_fq
  type      = "userpass"
}

resource "vault_generic_endpoint" "ns_user" {
  for_each             = local.ns_teams
  namespace            = vault_namespace.team[each.key].path_fq
  path                 = "auth/${vault_auth_backend.ns_userpass[each.key].path}/users/${each.key}-user"
  ignore_absent_fields = true

  data_json = jsonencode({
    password = var.demo_password
    policies = [vault_policy.ns_team_admin[each.key].name]
  })
}
