#!/usr/bin/env bash
# =============================================================================
# Start Smart Redact Worker (CPU)
# =============================================================================
set -euo pipefail

: "${SMARTSUITE_LICENSE_KEY:?Error: SMARTSUITE_LICENSE_KEY is not set}"
: "${SMARTSUITE_ENCRYPTION_KEY:?Error: SMARTSUITE_ENCRYPTION_KEY is not set}"

WORKER_VERSION="${WORKER_VERSION:-2.0.0}"
NETWORK="smart-suite-network"

docker network inspect "$NETWORK" >/dev/null 2>&1 || \
  docker network create "$NETWORK"

# No --health-cmd: the image ships a shell-free HEALTHCHECK, and --health-cmd would force /bin/sh, which the image lacks.
echo "Starting Smart Redact Worker (CPU)..."
docker run -d \
  --name smart-redact-worker \
  --network "$NETWORK" \
  --restart unless-stopped \
  -e "SMARTSUITE_MESSAGE_BROKER=RabbitMQ" \
  -e "SMARTSUITE_RABBITMQ_HOST=smart-suite-rabbitmq" \
  -e "SMARTSUITE_RABBITMQ_USERNAME=guest" \
  -e "SMARTSUITE_RABBITMQ_PASSWORD=guest" \
  -e "SMARTSUITE_MANAGER_URL=http://smart-suite-job-manager:9982/" \
  -e "SMARTSUITE_LICENSE_KEY=${SMARTSUITE_LICENSE_KEY}" \
  -e "SMARTSUITE_ENCRYPTION_KEY=${SMARTSUITE_ENCRYPTION_KEY}" \
  -e "SMARTSUITE_STORAGE_TYPE=HostFileSystem" \
  -v smart-suite-storage:/app/storage_folder \
  -v smart-suite-logs:/app/logs \
  "pdftoolsag/smart-redact-worker:${WORKER_VERSION}"

echo "Worker started."
echo "Inspect container health with: docker inspect --format='{{.State.Health.Status}}' smart-redact-worker"
