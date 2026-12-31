#!/bin/sh
# =============================================================================
# Stands in for the operator: stores the Smart Suite secrets in Vault and gives
# the Vault Agent a read-only AppRole. In your deployment the secrets are already
# in Vault, and the agent gets its role ID and secret ID from your provisioning.
# =============================================================================
set -eu

# Secrets: the license and encryption keys from .env, and the demo credentials of
# the RabbitMQ and PostgreSQL containers in docker-compose.yml
vault kv put secret/smart-suite \
  license_key="$SMARTSUITE_LICENSE_KEY" \
  encryption_key="$SMARTSUITE_ENCRYPTION_KEY" \
  rabbitmq_password="guest" \
  manager_database_connection_string="User ID=smartsuite;Password=smartsuite;Server=smart-suite-job-manager-db;Port=5432;Database=smartsuite;Maximum Pool Size=50;Timeout=30;" \
  >/dev/null

# The agent may read these secrets and nothing else
vault policy write smart-suite - <<'EOF'
path "secret/data/smart-suite" {
  capabilities = ["read"]
}
EOF

vault auth list | grep -q '^approle/' || vault auth enable approle
vault write auth/approle/role/smart-suite token_policies=smart-suite token_ttl=1h token_max_ttl=4h

# Hand the AppRole credentials to the agent, which runs as the Smart Suite user (UID 1654)
vault read -field=role_id auth/approle/role/smart-suite/role-id > /vault/approle/role_id
vault write -f -field=secret_id auth/approle/role/smart-suite/secret-id > /vault/approle/secret_id
chown 1654:1654 /vault/approle/role_id /vault/approle/secret_id
chmod 0400 /vault/approle/role_id /vault/approle/secret_id
