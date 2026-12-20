# Vault Platform Demo — Full Talk Track (UI + CLI)

A complete, spoken-word demo script for the ten-act `vault-platform-demo`. Most
acts have three blocks so you can run it however the room wants it:

1. **Show it's set up (UI)** — walk the Vault UI to prove the config exists and is governed.
2. **Generate it live (UI)** — click the button, produce a real secret/cert on screen.
3. **Do it in the CLI** — the same outcome as code, for the engineers.

Acts that run on a host (4, 5, 6, 7, 8, 10) add a **running proof** block. Every
act opens with **What this act presents**: the problem, how Vault handles it, what
is actually happening under the hood, and what the act does not show. That block
is for you, not for reading aloud. It is what lets you answer the second and third
question without guessing.

No call runs all ten. Pick the acts that match the drivers you heard in discovery.

**The thread through every act.** Each act is the same three moves: something
proves who it is (an auth method), a policy decides what that identity may do,
and Vault hands out the narrowest, shortest-lived thing that does the job, with
every request in the audit log. Say that once in Act 0 and point back to it as
you go. It is what makes ten features read as one platform.

---

## Pick your acts

| Act | What it shows                               | Toggle (`terraform.tfvars`) | Default | Time      |
| --- | ------------------------------------------- | --------------------------- | ------- | --------- |
| 0   | Framing                                     | —                           | always  | 30 sec    |
| 1   | KV + least privilege                        | —                           | always  | 5–7 min   |
| 2   | Dynamic database credentials                | —                           | always  | 7–9 min   |
| 3   | GitHub Actions via OIDC (no stored secret)  | —                           | always  | 6–8 min   |
| 4   | PKI + Vault Agent, Windows MariaDB          | —                           | always  | 8–10 min  |
| 5   | Same PKI, no agent (Ubuntu + nginx)         | —                           | always  | 5 min     |
| 6   | Certificates from a public CA (ACME)        | `enable_public_ca`          | off     | 5 min     |
| 7   | SSH certificate authority                   | `enable_ssh_ca`             | on      | 6 min     |
| 8   | AD password rotation (LDAP engine)          | `enable_ldap`               | off     | 6 min     |
| 9   | Internal PKI walkthrough, UI only           | `enable_pki_tour`           | on      | 8 min     |
| 10  | Certificates that renew themselves (fleet)  | `enable_cert_fleet`         | off     | 8 min     |
| 11  | Namespaces: a Vault per team                | `enable_namespaces`         | off     | 5 min     |

Suggested runs:

- **Secrets consolidation:** 0 → 1 → 2 → 3 → close (about 25 min).
- **Certificate lifecycle:** 0 → 9 → 10 → 4 or 5 → close. Act 9 teaches the
  pieces in the UI; Act 10 answers "what if nobody had to ask?"
- **Privileged access:** 0 → 2 → 7 → 8 → close.

Turning on an optional act is a change to `terraform.tfvars` and an apply. The
workspace is VCS-driven, so a push to `main` is a live apply. Do it well before
the call (Act 8 needs about 15 min, Act 10 about 10 min).

---

## Naming map (everything derives from `customer_name`)

Set this once in your shell so every command below is copy-paste ready. Use the
same value you set for `customer_name` in Terraform.

```bash
export CUSTOMER="castlebio"          # <-- match your terraform customer_name
export VAULT_ADDR="https://<your-hcp-vault-public-address>:8200"
export VAULT_NAMESPACE="admin"
# export VAULT_TOKEN=...         your admin token
```

| Thing                             | Name / path                                          |
| --------------------------------- | ---------------------------------------------------- |
| KV mount (Act 1, 3)               | `${CUSTOMER}-kv`, secret at `app/config`             |
| App policy (Act 1)                | `${CUSTOMER}-app`                                    |
| Userpass users (Act 1, 7)         | `appuser`, `technician`                              |
| Database engine (Act 2)           | `database_${CUSTOMER}`, role `${CUSTOMER}-role`      |
| CI JWT auth mount (Act 3)         | `jwt-github-${CUSTOMER}`                             |
| CI JWT role (Act 3)               | `github-actions-${CUSTOMER}`                         |
| CI policies (Act 3)               | `${CUSTOMER}-ci-kv`, `${CUSTOMER}-ci-pki`            |
| PKI root / intermediate (Act 4+)  | `pki_${CUSTOMER}` / `pki_int_${CUSTOMER}`            |
| AppRole auth mount (Act 4, 5, 6)  | `approle_${CUSTOMER}`                                |
| MariaDB PKI role (Act 4)          | `mysql-role-${CUSTOMER}`                             |
| Agent AppRole role / policy (4)   | `mysql-vault-agent` / `pki-mysql-${CUSTOMER}`        |
| nginx PKI role (Act 5)            | `web-role-${CUSTOMER}`                               |
| Agentless AppRole / policy (5)    | `web-agentless` / `pki-web-agentless-${CUSTOMER}`    |
| External CA mount (Act 6)         | `pki_ext_${CUSTOMER}`, role `public-web-${CUSTOMER}` |
| Public CA AppRole / policy (6)    | `web-public-ca` / `pki-public-${CUSTOMER}`           |
| SSH CA mount (Act 7)              | `ssh_${CUSTOMER}`                                    |
| SSH roles / policy (Act 7)        | `technician-${CUSTOMER}`, `technician-${CUSTOMER}-longterm` / `ssh-signer-${CUSTOMER}` |
| LDAP engine (Act 8)               | `ldap_${CUSTOMER}`, static roles `service-account-1`, `service-account-2` |
| Tour PKI roles (Act 9)            | `web-servers-example-com`, `web-servers-${CUSTOMER}-local` |
| AWS auth mount (Act 10)           | `aws_${CUSTOMER}`                                    |
| Fleet entity / group / policy (10)| `fleet-app-${CUSTOMER}`                              |
| Fleet PKI role (Act 10)           | `fleet-${CUSTOMER}`                                  |
| Namespaces (Act 11)               | `admin/${CUSTOMER}-dev`, `admin/${CUSTOMER}-cyber`; each has `secret/`, `team-admin`, `userpass/` user `<team>-user` |

Grab the live values before the call:

```bash
cd Demos/Vault/vault-platform-demo
terraform output                      # paths, URLs, per-act command blocks
terraform output -raw db_host
terraform output -raw mysql_instance_id
terraform output pki_tour             # Act 9
terraform output -raw fleet_app_url   # Act 10
terraform output namespaces_demo      # Act 11
```

---

## Pre-flight (2 min before the call)

Have these open and ready:

- **Vault UI** logged in as admin (HCP portal to your cluster, then "Open Vault UI").
- A **second browser profile or incognito window** for the Act 1 least-privilege login.
- **Two terminals**: one authenticated as admin, one you will log in as `appuser`
  (or `technician` for Act 7).
- **GitHub repo** tab (Actions + a draft branch) for Act 3.
- An **SSM session** ready, or the command handy, for the Windows box in Act 4.
- The **`agentless_web_url`** tab for Act 5 (and `public_ca_url` if Act 6 is on).
  For a clean, warning-free page, trust the demo root CA on your laptop first:
  run the commands in `terraform output demo_root_ca_trust`, and remove the trust
  after the demo (the same output has the removal command).
- The **`fleet_app_url`** tab for Act 10, with the `fleet-app-${CUSTOMER}` group
  **empty** (see Act 10).
- **HCP portal → your Vault cluster → Audit logs** tab for the close.

Rehearse the exact sequence once. Confirm the pain out loud before each act. You
are demoing to a driver, not at a feature.

---

## Act 0 — Framing (30 sec)

"Everything you are about to see was configured as code, in Terraform, through
HCP Terraform. Onboarding an app, a pipeline, or a server to Vault is a pull
request, not a console click. Based on what you told us, I'm going to show you
[pick from: a secret store with real access control, credentials that do not
exist until you ask for them, secrets delivered into a CI pipeline without a
stored secret, certificates that issue and rotate themselves, SSH access without
static keys, and service-account passwords nobody has to change by hand]. I will
show most of it two ways, in the UI and as code, so both sides of the room see
what they care about."

Name only the acts you will run. Listing ten things you then skip reads as filler.

---

## Act 1 — KV: "your password manager, but better" (5 to 7 min)

### What this act presents

- **The problem.** Static secrets (API keys, connection strings, service
  passwords) live in config files, wikis, CI variables, and shared password-manager
  folders. Nobody can say who read one last week, and access is granted to people,
  not to the applications that actually need the value.
- **How Vault handles it.** The KV version 2 engine stores secrets encrypted, with
  version history. Nothing reads a path unless a policy grants it, and a policy is
  attached to an identity that logged in through an auth method (here userpass;
  in production your IdP, or the platform the workload runs on).
- **Under the hood.** `appuser` logs in, gets a token carrying the
  `${CUSTOMER}-app` policy, and that policy names exact paths. Everything not
  named is denied. Every request, allowed or denied, is written to the audit log.
- **Why it matters.** This is the starting point for most programs, and it sets up
  the pattern every other act reuses: identity, then policy, then audit.
- **Not shown.** Secret sync out to cloud secret stores, and response wrapping for
  handing a secret to someone once.

**Confirm the driver:** "You are consolidating secrets off of a password manager
and scattered config files, right? Let's start exactly there."

### Show it's set up (UI)

1. Left nav **Secrets** → open **`${CUSTOMER}-kv`**. This is a KV version 2
   engine. Open the secret at **`app/config`**.
2. Show the data. "Versioned, encrypted at rest, and access controlled. Same
   job a password manager does, except every read is tied to an identity and a
   policy."
3. Click **Version History**. "Every write is a new immutable version. You can
   roll back, and you can see who changed what."
4. Left nav **Policies** → **`${CUSTOMER}-app`**. Read the HCL out loud: it can
   read only this app's KV path and can mint its own database credentials, and
   nothing else. "This is least privilege written down and enforced, not a wiki page."
5. Left nav **Access** → **Authentication Methods** → **userpass** → **appuser**.
   "This is the identity we will log in as. In production this is your Entra ID
   or LDAP over OIDC, the same login your people already use."

### Generate it live (UI)

1. In **`${CUSTOMER}-kv`**, click **Create secret +**. Path `app/rotation-demo`,
   add a key like `api_key` with any value, **Save**.
2. Open it, click **Create new version +**, change the value, **Save**. Flip
   through **Version History**. "New version, instantly, fully audited. No file
   to email around."

### Do it in the CLI

```bash
# Read the stored secret (as admin)
vault kv get ${CUSTOMER}-kv/app/config

# Write a new version
vault kv put ${CUSTOMER}-kv/app/config api_key=rotated-1234 db_username=${CUSTOMER}_svc
vault kv metadata get ${CUSTOMER}-kv/app/config      # see the version history
```

Now the separation-of-duties moment. In the second terminal:

```bash
vault login -method=userpass username=appuser        # password: your demo_password
vault kv get ${CUSTOMER}-kv/app/config               # works, it owns this path
vault kv get secret/some-other-team/config           # DENIED
vault policy read ${CUSTOMER}-app                     # show exactly why
```

**Land it:** "Deny by default. This identity sees its own path and nothing else.
That is least privilege and separation of duties, enforced at the API, logged on
every call."

Re-auth as admin before Act 2: `vault login <your-admin-token>`

---

## Act 2 — Dynamic database secrets (7 to 9 min). This is the one that sells.

### What this act presents

- **The problem.** A database password that never changes gets shared between
  apps and people. Rotating it means finding everything that uses it, so it never
  happens, and the database log says "app_user" did something, not who.
- **How Vault handles it.** The database secrets engine holds one privileged
  connection. A role holds the SQL Vault runs to create a user, plus a TTL. Each
  request creates a brand-new database user with its own password and a lease.
- **Under the hood.** When the lease expires, or someone revokes it, Vault runs
  the revocation SQL and the user is dropped. Revoking by prefix ends every
  outstanding credential from that role in one call. The consumer never sees the
  privileged account.
- **Why it matters.** There is no standing credential to steal, each consumer is
  individually traceable in the database, and nobody has to remember to rotate.
- **Not shown.** Having Vault rotate the privileged connection's own password so
  no human knows it, and the same pattern for cloud IAM credentials.

**Confirm the driver:** "The bigger shift is not where secrets live, it is how
credentials work. Today a database password exists forever and gets shared. Watch
what we do instead."

### Show it's set up (UI)

1. **Secrets** → **`database_${CUSTOMER}`**. Open the **Connections** tab, show
   **`${CUSTOMER}-postgres`**. "Vault holds one privileged connection to the
   database. Humans and apps never see it."
2. Open the **Roles** tab → **`${CUSTOMER}-role`**. Show the creation
   statement, the default TTL, and the max TTL. "This role says: when someone
   asks, create a brand new Postgres user with exactly these grants, and give it
   this lifetime."

### Generate it live (UI)

1. On the **`${CUSTOMER}-role`** page, click **Generate credentials**.
2. Read the result on screen: a unique username, a password, and a lease with a
   TTL. "This user did not exist a second ago. Vault just created it, live, in
   the database. Nobody stored this."
3. Click **Generate credentials** again. "Different user, different password.
   Every consumer gets its own short-lived identity, so you can trace any action
   back to exactly who or what requested it."

### Do it in the CLI

```bash
# Mint a credential that did not exist a second ago
vault read database_${CUSTOMER}/creds/${CUSTOMER}-role
```

Optional proof it is a real, working login (needs psql and your IP in `db_allowed_cidrs`):

```bash
PGPASSWORD='<password-from-above>' psql \
  "host=$(terraform output -raw db_host) user=<username-from-above> dbname=appdb sslmode=require" \
  -c "select current_user;"
```

Now make it disappear:

```bash
vault lease revoke -prefix database_${CUSTOMER}/creds/${CUSTOMER}-role
```

Re-run the psql command and it fails. "Gone. The user is dropped from the
database. There was no standing credential to steal, and nobody had to remember
to rotate it."

**Land it:** "This is the difference from traditional PAM. PAM vaults and rotates
a credential that always exists. Vault mints one that expires. There is simply
less to steal and less to manage."

---

## Act 3 — GitHub Actions + KV injection (6 to 8 min)

### What this act presents

- **The problem.** Pipelines need secrets, so secrets get pasted into CI settings,
  copied across repos, and never rotated. And to fetch anything from a vault, the
  pipeline needs a credential first: the "secret zero" problem.
- **How Vault handles it.** The JWT/OIDC auth method trusts GitHub's token issuer.
  GitHub mints a signed token for each workflow run. Vault checks the signature
  and then the claims bound on the role (which repository, which branch) before
  it issues a short-lived Vault token.
- **Under the hood.** The workflow asks GitHub for its OIDC token, exchanges it at
  `jwt-github-${CUSTOMER}` for a Vault token with two policies, reads one KV
  secret, and issues one certificate. The Vault token dies with the job.
- **Why it matters.** Nothing Vault-related is stored in GitHub at all. A fork or
  another repo cannot log in, because the claims don't match.
- **Not shown.** Other CI systems. The same pattern applies to any CI platform
  that issues OIDC tokens to its jobs.

**Confirm the driver:** "Your pipelines need secrets too, and hardcoding them in
GitHub or a runner is exactly the sprawl you are trying to kill. Here is how a
pipeline gets a secret without ever storing one."

### Show it's set up (UI)

1. **Secrets** → **`${CUSTOMER}-kv`** → **`app/config`**. "This is the same secret
   from the first act, and the only place it lives. GitHub never holds it."
2. **Access** → **Authentication Methods** → **`jwt-github-${CUSTOMER}`** →
   **`github-actions-${CUSTOMER}`**. "GitHub signs a token for every workflow run.
   Vault checks the signature against GitHub, then checks the claims bound here:
   this repository, this branch. No Role ID, no Secret ID, nothing stored."
3. **Policies** → show **`${CUSTOMER}-ci-kv`** and **`${CUSTOMER}-ci-pki`**. "One
   login, two capabilities: read this KV secret, and issue a certificate. Nothing else."

### Generate it live (UI)

1. In the **GitHub repo → Settings → Secrets and variables → Actions**, show the
   **Secrets** tab first: empty. "Nothing Vault-related is stored here. The
   Variables tab is just addresses and paths."
2. Switch to **Actions**. Run **Vault Secret Injection (GitHub OIDC)** (push to
   `main`, or click **Run workflow**). Open the run and show the **Summary**: the
   pipeline authenticated with GitHub OIDC, pulled the KV secret (value masked,
   SHA-256 shown), and issued a fresh PKI certificate with its serial and expiry.
   "The pipeline authenticated to Vault, pulled exactly what it needed, held no
   long-lived secret, and it is all auditable."
3. Run it again. "The certificate serial and expiry change every time. Each one is
   short-lived and expires on its own. Nothing is stored in the repo or the runner."
4. Edit **`${CUSTOMER}-kv/app/config`** (new version of `api_key`) and run the workflow
   again. The summary shows the new KV version and SHA-256. "Change it once in
   Vault and the pipeline picks it up."

> The pipeline proves the live Vault pull in CI; it does not re-deploy
> infrastructure. That keeps the demo fast and the story tight: secrets flow into
> the pipeline from Vault, on demand.

### Do it in the CLI

The workflow's login cannot be replayed by hand (the JWT only exists inside a
GitHub run), but the trust relationship and its boundary can be shown:

```bash
# 1. The role binding: what Vault requires of GitHub's token
vault read auth/jwt-github-${CUSTOMER}/role/github-actions-${CUSTOMER}

# 2. What that login is allowed to do: two policies, nothing else
vault policy read ${CUSTOMER}-ci-kv
vault policy read ${CUSTOMER}-ci-pki

# 3. Reproduce the SHA-256 the run summary printed, proving the value
vault kv get -field=api_key ${CUSTOMER}-kv/app/config | tr -d '\n' | sha256sum
```

**Land it:** "The pipeline never held a long-lived secret. It logged in, got a
secret and a certificate scoped to this one job, and everything it touched is in
the audit log. That is secret zero solved for CI."

---

## Act 4 — PKI + Vault Agent on Windows MariaDB (8 to 10 min)

### What this act presents

- **The problem.** Certificates are requested by ticket, installed by hand, and
  tracked in a spreadsheet, until one expires and takes a service down. Shorter
  certificate lifetimes multiply that work.
- **How Vault handles it.** The PKI engine runs a root and an intermediate CA.
  Roles say which names a requester may get and for how long. Vault Agent on the
  server logs in, requests a certificate, writes it to disk, and requests the next
  one before the current one expires.
- **Under the hood.** The agent authenticates with AppRole, renders the cert, key
  and chain through a template, and after each render runs a command (`FLUSH SSL`)
  so MariaDB reloads TLS without a restart. The database has no idea Vault exists;
  it only reads files.
- **Why it matters.** Renewal stops being an event. Expiry outages go away because
  nothing depends on a person remembering.
- **Be precise about keys.** With the issue endpoint used here, Vault generates the
  key pair, returns it over TLS, and keeps no copy. If a customer requires that the
  key never leave the host, the host generates a CSR and Vault signs it instead.
- **Not shown.** Signing the intermediate with an external CA (Act 9 covers the
  idea), and Kubernetes delivery (Vault Secrets Operator, CSI, cert-manager).

**Confirm the driver:** "Your servers need TLS certificates that issue and rotate
without a human and without downtime, including the databases. Shorter public
certificate lifetimes make manual renewal a non-starter. Here is Vault as your
CA, and an agent that keeps a live database's certificate fresh on its own."

### Show it's set up (UI)

1. **Secrets** → **`pki_${CUSTOMER}`**. Open **Issuers**, show the root CA. "Vault
   is its own certificate authority. In production this intermediate is signed
   once by your external CA, Sectigo or DigiCert or AD CS, and then Vault issues
   every leaf. Your CA is out of the per-certificate path."
2. **Secrets** → **`pki_int_${CUSTOMER}`** → **Roles**. Show **`mysql-role-${CUSTOMER}`**
   (the database server cert) and **`github-actions`** (the CI cert from Act 3).
   "Same intermediate, different consumers, each constrained to its own domains
   and TTLs."
3. Open the **Certificates** tab. "Every certificate Vault has issued is tracked
   here, by serial, which means you can revoke any one of them centrally."
4. **Access** → **`approle_${CUSTOMER}`** → **`mysql-vault-agent`**, and
   **Policies** → **`pki-mysql-${CUSTOMER}`**. "This is the identity the agent on
   the database server uses. It can issue its own server cert and renew its own
   token, nothing more."

### Generate it live (UI)

1. On **`pki_int_${CUSTOMER}`** → **Roles** → **`mysql-role-${CUSTOMER}`**, click
   **Generate certificate**. Common name `mysql.demo.internal`, generate.
2. Show the result: a certificate, a private key, the CA chain, a serial, and an
   expiry. "That is a complete, ready-to-use certificate, issued on demand. The
   agent on the server does exactly this, on a schedule, with no human."

### The running proof (this is the moment)

1. Connect to the Windows box:
   ```bash
   aws ssm start-session --target $(terraform output -raw mysql_instance_id)
   ```
2. Show the agent did its job and where the files landed:
   ```powershell
   Get-Content C:\Vault\logs\agent.log -Tail 20
   Get-ChildItem C:\Vault\certs           # cert.pem / key.pem / chain.pem, plain files
   ```
   "Vault Agent logged in with AppRole, pulled a certificate from Vault's PKI, and
   wrote it to disk as plain files. MariaDB just reads those files. No change to
   the database, no code, no secret embedded in it."
3. Show MariaDB is actually serving it:
   ```powershell
   & "C:\Program Files\MariaDB*\bin\mysql.exe" -uroot -p<pw> -e "SHOW VARIABLES LIKE 'have_ssl'; SHOW STATUS LIKE 'Ssl_server_not_after';"
   ```
4. The rotation moment. Tail the log and either wait for the TTL or force a
   re-issue, and watch the agent re-render the files and fire the reload hook:
   ```powershell
   Get-Content C:\Vault\logs\agent.log -Wait   # watch the next render + "FLUSH SSL executed"
   ```
   "The certificate just rotated under a live database. No restart, no dropped
   connections, no human. `FLUSH SSL` reloaded TLS in place. On MySQL 8 the same
   pattern uses `ALTER INSTANCE RELOAD TLS`."

### Do it in the CLI (the admin / platform-team view)

```bash
# Issue a server cert exactly like the agent does
vault write pki_int_${CUSTOMER}/issue/mysql-role-${CUSTOMER} \
  common_name=mysql.demo.internal ttl=72h

# See every issued cert, then revoke one by serial (central kill switch)
vault list pki_int_${CUSTOMER}/certs
vault write pki_int_${CUSTOMER}/revoke serial_number="<serial-with-colons-or-dashes>"
```

**Land it:** "In production the intermediate is signed once by your external CA.
After that, Vault issues and rotates every leaf certificate, Vault keeps no copy of
the private key, and no machine ever holds a long-lived cert. That's how you handle
short certificate lifetimes without a renewal fire drill."

---

## Act 5 — Same PKI, no agent (Ubuntu + nginx) (5 min)

### What this act presents

- **The problem.** Platform teams push back on installing another agent on every
  host, and some hosts (appliances, locked-down images) can't take one.
- **How Vault handles it.** Vault is an API. The PKI role and the identity are the
  contract; the client can be anything that can make an HTTPS call.
- **Under the hood.** A systemd timer runs a short shell script every 10 seconds.
  It checks how long the current certificate has left. Under 20 seconds, it logs
  in with AppRole, requests a 30-second certificate that names the host's real
  public hostname and IP (read from the EC2 metadata service), writes the files
  atomically, and reloads nginx. Over 20 seconds, it exits.
- **Why it matters.** The same governance as Act 4 with no new software on the
  box. A new serial every 20 seconds makes the point that rotation is routine.
- **What the browser shows.** With the demo root CA trusted on your laptop, the
  page loads with a padlock, and clicking the padlock shows the current serial.
  Without that trust you get a warning, and because the certificate changes every
  20 seconds the browser keeps asking you to approve it again. Trust the root
  before the call.
- **Demo shortcut to name if asked.** The AppRole secret ID sits on disk. In
  production the host would log in with its cloud identity instead (Act 10).

**Confirm the objection:** "We're not deploying another agent on every host." Act
5 answers that. The Vault side matches Act 4 (same intermediate, an AppRole, a PKI
role), but the client is a shell script on a systemd timer.

### Show it's set up (UI)

1. **Secrets** → **`pki_int_${CUSTOMER}`** → **Roles** → **`web-role-${CUSTOMER}`**.
   "Same intermediate as the database. A different role, scoped to this web tier."
2. **Access** → **`approle_${CUSTOMER}`** → **`web-agentless`**, and **Policies** →
   **`pki-web-agentless-${CUSTOMER}`**. "The script's identity. Issue on one role,
   nothing else."

### The running proof

1. Open **`agentless_web_url`**. With the demo root CA trusted, it loads with a
   padlock and no warning. The page shows the current **serial**, subject, the
   names on the certificate (the host's public hostname and IP), issuer, validity
   window, and the last 10 serials this host has served. Click the padlock to show
   the same serial in the browser's own certificate viewer.
2. The money shot: **refresh every few seconds.** About every 20 seconds the serial
   changes, **Valid until** moves to about 30 seconds out, the rotation counter
   increments, and the previous serial drops into the history list. "Every 20
   seconds this server gets a brand new certificate and a brand new private key,
   and nobody touched it. Your real cadence would be days or hours. The mechanism
   is the same."
   ASK: "How often do you rotate certificates on servers like this today, and
   what happens when one gets missed?" [PAUSE]
3. Connect and show the mechanism:
   ```bash
   $(terraform output -raw ssm_connect_agentless_web)
   sudo cat /usr/local/bin/vault-cert-rotate.sh
   systemctl list-timers vault-cert-rotate.timer
   tail -f /var/log/vault-cert-rotate.log     # watch it check every 10s, rotate every ~20s
   ```
   "That's the whole thing. `curl` to AppRole login, `curl` to the PKI issue
   endpoint, write three PEM files, `systemctl reload nginx`. No agent, no daemon,
   no long-lived token on disk. The token it logs in with has a 5-minute TTL and
   is thrown away."
4. Show the no-op path in the log: every other check says "nothing to do." "It
   checks remaining life first. Under the threshold it re-issues; otherwise it
   exits. That's what makes it safe to run every 10 seconds, or once a day."
5. Optional, force one on demand:
   ```bash
   sudo /usr/local/bin/vault-cert-rotate.sh --force
   openssl x509 -in /etc/vault-pki/cert.pem -noout -serial -dates
   ```
   nginx was **reloaded**, not restarted, so existing connections stayed up.

### Do it in the CLI

```bash
terraform output agentless_verify_hint      # the full command set
vault read pki_int_${CUSTOMER}/roles/web-role-${CUSTOMER}
vault policy read pki-web-agentless-${CUSTOMER}
```

**Land it:** "Vault doesn't care what the client is. Agent, sidecar, CSI driver,
GitHub Actions, or forty lines of bash: the identity and the PKI role are the
contract. Pick whatever your platform team will actually operate."

Defaults are deliberately aggressive so a refresh shows the rotation: 30-second
cert, re-issue with 20 seconds left, timer every 10 seconds. These certs aren't
kept in Vault's certificate list (`no_store`), because something that lives 30
seconds is never revoked, it just expires. Real deployments run a longer TTL.

---

## Act 6 — Certificates from a public CA (5 min) — `enable_public_ca` (default off)

### What this act presents

- **The problem.** Internal certificates and publicly trusted ones usually run
  through two different processes, two teams, and two sets of credentials.
- **How Vault handles it.** The `pki-external-ca` engine doesn't sign anything
  itself. It acts as an ACME client to an external CA, and Vault, not the host,
  answers the domain-ownership challenge through DNS.
- **Under the hood.** Vault holds the ACME account and Route53 credentials scoped
  to one hosted zone. The host asks Vault for a certificate with the same kind of
  call as Act 5. Vault places the DNS-01 record, the CA validates it, and Vault
  returns the certificate.
- **Why it matters.** One request pattern, one identity model and one audit trail,
  whether the certificate chains to your internal root or a public CA.
- **Status.** This act has not been run end to end against a live domain.

**Confirm the driver:** "Some of your certificates have to chain to a public CA,
for anything a browser or a partner hits. Today that's a separate process from
your internal certs."

Before you turn this on: it needs a domain you control in Route53, it needs Vault
Enterprise 2.0.0 or later, and the default directory is Let's Encrypt **staging**
(not browser-trusted). **This act has not been run end to end against a live
domain yet.** Rehearse it before putting it in front of a customer.

### Show it's set up (UI)

1. **Secrets** → **`pki_ext_${CUSTOMER}`**. "This engine doesn't sign anything.
   It talks ACME to an external CA. Vault holds the ACME account and the DNS
   credentials, and solves the domain challenge itself."
2. **Policies** → **`pki-public-${CUSTOMER}`**, and **Access** →
   **`approle_${CUSTOMER}`** → **`web-public-ca`**. "Same pattern as Act 5: an
   identity that can order on one role, nothing else."

### The running proof

1. Open **`public_ca_url`**. Same box as Act 5, second nginx site, matched by name.
2. On the box (SSM), compare the two trust roots:
   ```bash
   openssl x509 -in /etc/vault-pki/cert.pem        -noout -issuer   # your Vault intermediate
   openssl x509 -in /etc/vault-pki-public/cert.pem -noout -issuer   # the external CA
   tail -n 40 /var/log/vault-public-cert.log
   ```
   "One host, one client pattern, two CAs. The host never touched DNS and never
   solved a challenge. Vault did."

Do not force a re-order live. Public CAs rate-limit issuance (Let's Encrypt
production allows 5 per identical name set per 7 days), so Act 5 stays the
"watch it rotate" moment.

### Do it in the CLI

```bash
terraform output public_ca_verify_hint      # verification commands for the host
```

**Land it:** "Internal or public, the request looks the same to the application.
One identity model, one audit trail, whichever CA signs it."

If asked about licensing: PKI External CA certificates are metered as their own
unit, separate from client count. Confirm the entitlement with the account team
before positioning it.

---

## Act 7 — SSH certificate authority (6 min) — `enable_ssh_ca` (default on)

### What this act presents

- **The problem.** SSH public keys get copied into `authorized_keys` on every
  host and stay there long after the person or job is gone. Nobody has a full
  list of which key opens which server.
- **How Vault handles it.** The SSH secrets engine is a certificate authority for
  SSH. A user's public key is signed into a certificate that names who it is for
  (the principal) and when it stops working.
- **Under the hood.** The target host trusts one thing: the CA's public key, set
  in `TrustedUserCAKeys`. It never calls Vault. At login, sshd checks the
  certificate's signature, principal and validity locally. The `technician`
  identity can sign on two roles and do nothing else.
- **Why it matters.** No keys to distribute or clean up per host, and access ends
  on its own when the certificate expires.
- **The trade-off to say out loud.** Removing the signing role stops new
  certificates; one already issued works until it expires. That is why the
  default lifetime is one hour.
- **Not shown.** Boundary, for brokered sessions and recording on top of this.

**Confirm the driver:** "How do people and automation get SSH access today, and
who removes the key when someone leaves? Static keys outlive the people they were
issued to."

Pre-req: paste the exports from `terraform output ssh_ca_demo_env`. It also logs you
in as the `technician` userpass identity, not admin, so the policy boundary is real.

### Show it's set up (UI)

1. **Secrets** → **`ssh_${CUSTOMER}`** → **Roles**. Show
   **`technician-${CUSTOMER}`** (1 hour) and **`technician-${CUSTOMER}-longterm`**
   (10 years, the "devices that go dark" case). "The CA's private key lives here
   and never leaves."
2. **Policies** → **`ssh-signer-${CUSTOMER}`**. "Sign on these two roles. That's it."

### The running proof

1. Show the target trusts only the CA public key (`TrustedUserCAKeys`). It has no
   key pair for you and never talks to Vault. `terraform output ssh_ca_ca_public_key`
   is that key.
2. Connect:
   ```bash
   ./scripts/ssh-ca/connect.sh              # 1h technician cert
   ./scripts/ssh-ca/connect.sh --longterm   # 10-year cert
   ```
   Show the `ssh-keygen -L` output: principal `demo-tech`, validity, serial.
   "Vault signed a public key. sshd checked the signature locally. No static key,
   no password."
3. The boundary. As `technician`, try something else:
   ```bash
   vault kv get ${CUSTOMER}-kv/app/config   # DENIED
   ```
4. Revocation (admin token required):
   ```bash
   ./scripts/ssh-ca/revoke-and-test.sh
   ```
   It deletes the signing role. New signing fails; the cert already issued keeps
   working until its TTL. Say that trade-off out loud: it's why short TTLs matter.
   Re-run the apply afterward to recreate the role.

**Land it:** "Same idea as the PKI acts: short-lived certificates instead of
long-lived credentials, issued against an identity and a policy."

---

## Act 8 — AD password rotation via the LDAP engine (6 min) — `enable_ldap` (default off)

Heavy: a Windows domain controller that takes about **15 min to bootstrap**. Turn
it on and apply well before the call, only for AD-heavy accounts. Needs
`ldap_admin_password` and an allowed-CIDR list that includes the HCP Vault egress IP.

### What this act presents

- **The problem.** Long-lived Active Directory service accounts whose passwords
  never change, because something somewhere depends on them and nobody is sure
  what.
- **How Vault handles it.** The LDAP secrets engine takes over an existing
  account's password with a static role. Vault rotates it on a schedule, and
  consumers read the current value from Vault instead of keeping a copy.
- **Under the hood.** Each static role maps to one AD account (`svc-app1`,
  `svc-app2`). Vault sets a new password in AD every rotation period, 120 seconds
  in this demo, and records when it last rotated.
- **Why it matters.** The account and its group memberships stay as they are, so
  nothing has to be rebuilt; only the password stops being permanent.
- **Contrast with Act 2.** Act 2 creates accounts that didn't exist. Act 8 manages
  accounts that already do.
- **Not shown.** Dynamic AD accounts and service-account check-out.

**Confirm the driver:** "You have service accounts whose passwords nobody dares
change because something depends on them."

### Show it's set up (UI)

1. **Secrets** → **`ldap_${CUSTOMER}`** → **Roles**. Show the static roles
   **`service-account-1`** and **`service-account-2`**, each mapped to an existing
   AD account (`svc-app1`, `svc-app2`) with a rotation period. "These accounts
   already existed. Vault took over their passwords."

### Generate it live (CLI)

```bash
vault read ldap_${CUSTOMER}/static-cred/service-account-1           # current password
vault write -f ldap_${CUSTOMER}/rotate-role/service-account-1       # rotate now
vault read ldap_${CUSTOMER}/static-cred/service-account-1           # new password
./scripts/ldap/verify-rotation.sh ldap_${CUSTOMER} service-account-1  # before/after proof
```

The password changes; `last_vault_rotation` and `ttl` move. Left alone, it rotates
every 120 seconds in this demo.

**Land it:** "Act 2 mints accounts that didn't exist. This takes over an account
that does and rotates it on a schedule. Two answers to two different legacy
problems."

---

## Act 9 — Internal PKI walkthrough in the UI (8 min) — `enable_pki_tour` (default on)

UI only, no infrastructure. Run it before Act 4 for a room that hasn't seen Vault
PKI, or on its own with Act 10 as the follow-on. `terraform output pki_tour` has
the names and exact requests.

### What this act presents

- **The problem.** Internal certificate requests are manual: a form, a reviewer
  checking the names and the lifetime by eye, and a CA operator. That doesn't
  scale to short lifetimes.
- **How Vault handles it.** The rules a reviewer applies (which domains, how long,
  which key type) are written into a role, and Vault enforces them on every
  request.
- **Under the hood.** A root CA mount and an intermediate CA mount, each with an
  issuer whose private key was generated inside Vault and can't be exported. Every
  certificate carries URLs for the issuing CA, the CRL and OCSP. The CRL rebuilds
  itself on revocation, with delta CRLs every 5 minutes, and expired certificates
  are tidied automatically.
- **Why it matters.** Requests that fit the rules are issued immediately. Requests
  that don't are refused, with no reviewer in the loop.
- **Not shown.** Signing this intermediate with an existing enterprise CA, which
  is a single CSR-and-sign step.

**Confirm the driver:** "How does someone get an internal certificate today, and
who checks that what they asked for is allowed?"

### Show it's set up (UI)

1. **Secrets** → **`pki_${CUSTOMER}`** → **Overview**, then **Issuers**. One issuer
   per mount. Show the **Generate** menu (rotate root, sign intermediate) but
   don't run it.
2. **`pki_int_${CUSTOMER}`** → **Overview**. "This intermediate can be signed by
   your existing root, a Windows CA for example, so nothing has to trust anything
   new."
3. **Roles**. "Each role is the set of rules an approver checks by hand today."
   Show **`web-servers-example-com`** (90 days max) and
   **`web-servers-${CUSTOMER}-local`** (30 days max).
4. **Keys**. The issuer's key is listed, not shown. "Generated in Vault, never
   exported."
5. **Configuration** → **Global URLs**. The CA, CRL and OCSP addresses baked into
   every certificate. Open the CRL URL in a browser tab to show it is live and
   public. CRLs rebuild automatically and old certs are tidied on a schedule.

### Generate it live (UI)

1. On **`web-servers-${CUSTOMER}-local`**, **Generate Certificate**: CN
   `test.${CUSTOMER}.local`, TTL `8760h`. **Not valid after** is 30 days out, not a
   year. "You asked for a year; policy said 30 days."
2. Same role, CN `test.example.com`: refused. "Outside this role's domain. No
   ticket, no reviewer, just no."
3. Optional: **Certificates** tab → open the cert → **Revoke**.

### Do it in the CLI

```bash
vault write pki_int_${CUSTOMER}/issue/web-servers-${CUSTOMER}-local \
  common_name=test.${CUSTOMER}.local ttl=8760h        # issued, capped at 30 days
vault write pki_int_${CUSTOMER}/issue/web-servers-${CUSTOMER}-local \
  common_name=test.example.com                        # refused
```

**Land it:** "The rules are enforced on every request, not checked by hand, and a
person asking for a year gets what policy allows. Now, what if nobody had to ask?"
→ Act 10.

---

## Act 10 — Certificates that renew themselves (8 min) — `enable_cert_fleet` (default off)

Apply about 10 min before the call. **The opening state matters:** the
`fleet-app-${CUSTOMER}` group must have **no member entities**, or the "no
certificates" opening is gone. If you rehearsed, remove the entity again.

### What this act presents

- **The problem.** Even with automation, deciding which machines may get which
  certificates is usually spread across scripts and pipelines, and taking access
  away means finding every place a certificate landed.
- **How Vault handles it.** Machines log in with the identity their cloud already
  gives them, and permission comes from group membership in Vault's identity
  system. Add the identity to the group and every machine can get certificates;
  remove it and they can't.
- **Under the hood.** Each VM signs an AWS identity request with its instance
  role. Vault verifies it with AWS, so there is no password, token or secret ID on
  the box. All VMs map to one Vault entity, and the entity's group carries the
  policy. Vault Agent requests a 30-second certificate. When it is denied it
  exits, and systemd restarts it 5 seconds later, which is why a grant shows up
  within about 10 seconds.
- **Why it matters.** This is secret zero solved for machines, and access decided
  in one place. A revoke takes effect as each certificate expires, without
  anyone touching a host.
- **Not shown.** The same pattern with Azure managed identities, GCP service
  accounts or Kubernetes service accounts.

**Confirm the driver:** "When a certificate expires in production today, how do you
find out?"

### The opening

1. Open **`fleet_app_url`**. Every VM says **NO CERTIFICATE**. The instance ID
   changes as the page refreshes across VMs behind the load balancer. "The agent is
   running and logged in on every box. Vault just hasn't said they may have a
   certificate."

### Show it's set up (UI)

1. **Access** → **`aws_${CUSTOMER}`**. "These VMs log in with the identity AWS
   gives them. No password or token on the box. That's secret zero, gone."
2. **Access** → **Entities** → **`fleet-app-${CUSTOMER}`**, then **Groups** →
   **`fleet-app-${CUSTOMER}`**. The group carries the policy; the entity isn't in it.
3. **Policies** → **`fleet-app-${CUSTOMER}`**: issue/sign on one role
   (`fleet-${CUSTOMER}`), nothing else.

### Grant it live (UI)

1. **Groups** → **`fleet-app-${CUSTOMER}`** → **Edit group** → **Member Entity
   IDs** → add **`fleet-app-${CUSTOMER}`** → **Save**.
2. Back to **`fleet_app_url`**. Within about 10 seconds each VM shows **VALID**, its
   own hostname as the CN, a 30-second lifetime, and the "certificates on this VM"
   count climbing. "Every machine is renewing on its own, every 30 seconds in this
   demo. In production that's days or hours, same mechanism."
3. Remove the entity from the group → **Save**. Within about 30 seconds each VM goes
   **EXPIRED**. "Take the permission away and the exposure ends on its own. Nobody
   had to find the certificates."

### Do it in the CLI

`terraform output fleet_demo_commands` has the exact lines, including the entity ID:

```bash
echo '{"member_entity_ids":["<entity-id>"],"policies":["fleet-app-'${CUSTOMER}'"]}' \
  | vault write identity/group/name/fleet-app-${CUSTOMER} -     # grant
echo '{"member_entity_ids":[],"policies":["fleet-app-'${CUSTOMER}'"]}' \
  | vault write identity/group/name/fleet-app-${CUSTOMER} -     # revoke
vault read pki_int_${CUSTOMER}/roles/fleet-${CUSTOMER}
```

**Land it:** "Who can get which certificate is decided in one place, by identity.
Grant it and every machine looks after itself; take it away and the exposure ends
on its own."

**If it doesn't appear:** SSM to a VM and run `sudo journalctl -u vault-agent -n 30`.
A 403 means the group change hasn't landed (or the wrong entity was added); a login
error means the AWS auth role or IAM role binding is off.

---

## Act 11 — Namespaces: a Vault per team (5 min) — `enable_namespaces` (default off)

Vault config only, no infrastructure. Needs Vault Enterprise or HCP Vault
Dedicated. `terraform output namespaces_demo` has the full paths and the exact
commands. On HCP the namespaces sit under `admin`.

### What this act presents

- **The problem.** Once more than one team uses Vault, each wants its own space:
  its own secrets, logins and policies, without seeing anyone else's. Separate
  clusters per team multiply the operating work.
- **How Vault handles it.** A namespace is an isolated environment inside one
  cluster, with its own secrets engines, auth methods, policies, entities, groups
  and tokens. Teams manage their own; the platform team runs the cluster.
- **Under the hood.** Paths inside a namespace are relative to it, so two teams can
  both have `secret/app/config` without colliding. A token is issued in a
  namespace and its policies apply there, so a team's token can't read a sibling
  namespace.
- **Why it matters.** Delegated administration and tenant isolation on one
  platform, instead of a cluster per team.
- **Not shown.** Sharing a policy across namespaces (group policy application),
  cross-namespace access, and namespace quotas.

**Confirm the driver:** "How many teams would use Vault, and do they need to manage
their own secrets and access without seeing each other's?"

### Show it's set up (UI)

1. **Namespace picker** → show **`${CUSTOMER}-dev`** and **`${CUSTOMER}-cyber`**
   under `admin`.
2. Switch to **`${CUSTOMER}-dev`** → **Secrets** → **`secret/`** → **`app/config`**.
   The `owner` field says `dev`.
3. Switch to **`${CUSTOMER}-cyber`** → **Secrets** → **`secret/`** →
   **`app/config`**. Same path, different secret, `owner` is `cyber`. "Same path,
   two namespaces, two secrets. No naming convention needed to keep them apart."
4. In either namespace, **Access** → **Auth methods** → **`userpass/`** (its own
   login, with `<team>-user`), then **Policies** → **`team-admin`**: full control
   of `secret/`, nothing else.

### Generate it live (CLI)

```bash
# Platform view: the admin token sees every child namespace
vault namespace list

# Log in as the dev team, inside the dev namespace (prompts for demo_password)
A_TOKEN=$(vault login -token-only -namespace=admin/${CUSTOMER}-dev \
  -method=userpass username=dev-user)

# Its own secret: works
VAULT_TOKEN=$A_TOKEN vault kv get -namespace=admin/${CUSTOMER}-dev -mount=secret app/config

# Same path in the sibling namespace, same token: permission denied
VAULT_TOKEN=$A_TOKEN vault kv get -namespace=admin/${CUSTOMER}-cyber -mount=secret app/config
```

On self-managed Vault Enterprise with no parent namespace, drop the `admin/`
prefix.

**Land it:** "One cluster to run, but every team works in its own isolated space.
The same path in two namespaces is two different secrets, and a token from one
can't reach the other."

---

## Close — "and it is all governed" (2 to 3 min)

"Everything we just did, who did it and what they touched, your audit and
compliance teams need that."

1. Open **HCP portal → your Vault cluster → Audit logs**. (On HCP, HashiCorp
   manages the audit backend, so this is the portal, not a local file. On
   self-managed Vault you enable a file or syslog audit device directly.)
2. Show entries from the last 30 minutes for the acts you ran: the denied KV read,
   the dynamic database credential, the GitHub OIDC pipeline login, the certificate
   issuance, the SSH signing, the fleet logins. "Every request and response,
   tamper-evident. One identity model, one audit trail, across secrets, pipelines,
   certificates, and access."

Then stop. If they ask about human session access and recording, that is Boundary,
and that is a POC conversation, not a live stand-up in this call.

---

## Objection handling quick hits

- **"We already have a password manager / Key Vault."** Those store static
  secrets well. They do not mint short-lived database or cloud credentials on
  demand, they are not a CA that rotates certs in place, and they do not give you
  one identity model and audit trail across humans, apps, and pipelines.
- **"Isn't dynamic secrets risky if Vault is down?"** Vault is deployed HA, and
  HCP runs it for you with replication and automated snapshots. The alternative,
  long-lived shared credentials, is the actual standing risk.
- **"This looks like a lot to run."** You just watched HCP Vault do it. You
  consume it, HashiCorp operates the cluster. The config is Terraform, so it is
  version controlled and repeatable, not console clicks.
- **"Why not just script cert renewal?"** Act 5 *is* a script, and that's fine. The
  difference is that the identity, the role, and the audit trail live in Vault, so
  the script is replaceable and the control isn't.
- **"We're not installing another agent."** Act 5. Vault doesn't require one.
- **"We already have an enterprise CA."** Keep it. Sign Vault's intermediate with it
  once (Act 9) and Vault handles the high-volume, short-lived issuance underneath.
- **"Revoking an SSH cert doesn't kill an active one?"** Correct, which is why the
  default TTL is one hour (Act 7). Short lifetimes are the control.

---

## Reset between runs (so the demo is repeatable)

```bash
# Revoke any leftover dynamic DB leases
vault lease revoke -prefix database_${CUSTOMER}/creds/${CUSTOMER}-role

# Remove the throwaway KV secret created during the live UI step
vault kv metadata delete ${CUSTOMER}-kv/app/rotation-demo

# Act 10: empty the fleet group again so the next run opens on NO CERTIFICATE
echo '{"member_entity_ids":[],"policies":["fleet-app-'${CUSTOMER}'"]}' \
  | vault write identity/group/name/fleet-app-${CUSTOMER} -
```

- Acts 4 and 5 keep renewing on their own and need no reset.
- Act 7: if you ran `revoke-and-test.sh`, re-run the apply to recreate the signing role.
- Act 9 certs are short-lived and tidied automatically; revoke any you want gone.

Tear the whole environment down when the demo cycle is done (see the Teardown
section of `DEMO-RUNBOOK.md` for order). RDS, the Windows box, and the fleet are
public by design and should not linger.
