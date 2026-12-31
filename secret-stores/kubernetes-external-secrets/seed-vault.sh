#!/bin/sh
# =============================================================================
# Stands in for the operator: stores the Smart Suite secrets in the sample's
# Vault, and gives External Secrets Operator a read-only Vault token, kept in
# the Kubernetes Secret vault-token. In your cluster the secrets are already in
# your store, and External Secrets Operator logs in to it as you configure in
# the SecretStore.
#
# Usage: SMARTSUITE_LICENSE_KEY=... SMARTSUITE_ENCRYPTION_KEY=... ./seed-vault.sh
# =============================================================================
set -eu

: "${SMARTSUITE_LICENSE_KEY:?set SMARTSUITE_LICENSE_KEY}"
: "${SMARTSUITE_ENCRYPTION_KEY:?set SMARTSUITE_ENCRYPTION_KEY}"

kubectl wait -n vault --for=condition=Available deployment/vault --timeout=120s >/dev/null

# Secrets: the license and encryption keys, and the demo credentials of the
# RabbitMQ and PostgreSQL pods in smart-suite.yaml
kubectl exec -i -n vault deploy/vault -- sh -s >/dev/null <<EOF
export VAULT_TOKEN=root
vault kv put secret/smart-suite \
  license_key='${SMARTSUITE_LICENSE_KEY}' \
  encryption_key='${SMARTSUITE_ENCRYPTION_KEY}' \
  rabbitmq_password='guest' \
  manager_database_connection_string='User ID=smartsuite;Password=smartsuite;Server=smart-suite-job-manager-db;Port=5432;Database=smartsuite;Maximum Pool Size=50;Timeout=30;'
vault policy write smart-suite - <<'POLICY'
path "secret/data/smart-suite" {
  capabilities = ["read"]
}
POLICY
EOF

# A token that may read these secrets and nothing else
token=$(kubectl exec -n vault deploy/vault -- \
  env VAULT_TOKEN=root vault token create -policy=smart-suite -period=24h -field=token)

kubectl create namespace smart-suite --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl create secret generic vault-token -n smart-suite --from-literal=token="$token" \
  --dry-run=client -o yaml | kubectl apply -f - >/dev/null

echo "Stored the Smart Suite secrets in Vault and the token for External Secrets Operator in smart-suite/vault-token"
