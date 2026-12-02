#!/usr/bin/env bash
# =============================================================================
# ACT 10 bootstrap - self-renewing certificate fleet (customer: ${customer_name})
#
# 1. install Vault (agent only) + python3/openssl
# 2. write the Vault Agent config with this VM's hostname as the cert CN
# 3. start Vault Agent (AWS IAM auto-auth) and the status page on :8080
#
# No Vault credentials are written to this machine. The agent logs in with the
# instance profile; whether it may issue a cert is decided by a Vault group.
# =============================================================================
set -euxo pipefail
exec > >(tee -a /var/log/act10-bootstrap.log) 2>&1

export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y unzip curl openssl python3 ca-certificates

# --- Vault binary (agent mode only) ------------------------------------------
curl -fsSL -o /tmp/vault.zip \
  "https://releases.hashicorp.com/vault/${vault_version}/vault_${vault_version}_linux_amd64.zip"
unzip -o /tmp/vault.zip -d /usr/local/bin
chmod 0755 /usr/local/bin/vault
/usr/local/bin/vault version

# --- Who am I (IMDSv2) -------------------------------------------------------
IMDS_TOKEN=$(curl -fsS -X PUT http://169.254.169.254/latest/api/token \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
md() { curl -fsS -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" "http://169.254.169.254/latest/meta-data/$1"; }
HOSTNAME_FQDN=$(md local-hostname)
INSTANCE_ID=$(md instance-id)
AZ=$(md placement/availability-zone)

# --- App user and files ------------------------------------------------------
id fleetapp >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin fleetapp
install -d -m 0755 /opt/fleet-app /opt/fleet-app/tls /etc/vault-agent.d
echo '${app_py_b64}' | base64 -d > /opt/fleet-app/app.py
cat > /opt/fleet-app/instance.json <<JSON_EOF
{"instance_id": "$INSTANCE_ID", "hostname": "$HOSTNAME_FQDN", "az": "$AZ", "customer": "${customer_name}"}
JSON_EOF

# --- Vault Agent config ------------------------------------------------------
cat > /etc/vault-agent.d/agent.hcl <<'AGENT_EOF'
${agent_hcl}
AGENT_EOF
sed -i "s/__HOSTNAME__/$HOSTNAME_FQDN/g" /etc/vault-agent.d/agent.hcl

# --- systemd units -----------------------------------------------------------
cat > /etc/systemd/system/vault-agent.service <<'UNIT_EOF'
[Unit]
Description=Vault Agent - renders this VM's TLS certificate
After=network-online.target
Wants=network-online.target

[Service]
ExecStart=/usr/local/bin/vault agent -config=/etc/vault-agent.d/agent.hcl
# Until the Vault group grants access the agent exits after a failed render;
# restarting every 5s is the retry loop that makes "grant" show up quickly.
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT_EOF

cat > /etc/systemd/system/fleet-app.service <<'UNIT_EOF'
[Unit]
Description=Act 10 status page - shows this VM's certificate
After=network-online.target

[Service]
User=fleetapp
ExecStart=/usr/bin/python3 /opt/fleet-app/app.py
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
UNIT_EOF

systemctl daemon-reload
systemctl enable --now fleet-app.service
systemctl enable --now vault-agent.service

echo "Act 10 bootstrap complete on $INSTANCE_ID ($HOSTNAME_FQDN)"
