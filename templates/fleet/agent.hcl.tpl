# Vault Agent - Act 10 fleet VM. Rendered by Terraform; __HOSTNAME__ is
# replaced at boot with this VM's private DNS name (its certificate CN).
pid_file = "/run/vault-agent.pid"

vault {
  address   = "${vault_addr}"
  namespace = "${vault_namespace}"

  # Fail fast instead of backing off for minutes: systemd restarts the agent
  # every few seconds, so the moment the group grants access, certs appear.
  retry {
    num_retries = 2
  }
}

# The VM's IAM instance profile is its identity. No secret on disk.
auto_auth {
  method "aws" {
    mount_path = "auth/${aws_auth_mount}"
    config = {
      type = "iam"
      role = "${aws_auth_role}"
    }
  }
}

template_config {
  exit_on_retry_failure = true
}

# Both templates share one request (same path + arguments), so the cert and
# key always match. Agent re-requests before the certificate expires.
template {
  contents    = "{{ with secret \"${pki_issue_path}\" \"common_name=__HOSTNAME__\" }}{{ .Data.certificate }}\n{{ .Data.issuing_ca }}{{ end }}"
  destination = "/opt/fleet-app/tls/tls.crt"
  perms       = "0644"
}

template {
  contents    = "{{ with secret \"${pki_issue_path}\" \"common_name=__HOSTNAME__\" }}{{ .Data.private_key }}{{ end }}"
  destination = "/opt/fleet-app/tls/tls.key"
  perms       = "0600"
}
