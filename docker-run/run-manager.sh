#!/usr/bin/env bash
# =============================================================================
# Start Smart Suite Manager
# =============================================================================
set -euo pipefail

: "${SMARTSUITE_LICENSE_KEY:?Error: SMARTSUITE_LICENSE_KEY is not set}"
: "${SMARTSUITE_ENCRYPTION_KEY:?Error: SMARTSUITE_ENCRYPTION_KEY is not set}"

VERSION="${VERSION:-2.0.0}"
NETWORK="smart-suite-network"

docker network inspect "$NETWORK" >/dev/null 2>&1 || \
  docker network create "$NETWORK"

# No --health-cmd: the image ships a shell-free HEALTHCHECK, and --health-cmd would force /bin/sh, which the image lacks.
echo "Starting Smart Suite Manager..."
docker run -d \
  --name smart-suite-job-manager \
  --network "$NETWORK" \
  --restart unless-stopped \
  -p 9982:9982 \
  -e "SMARTSUITE_MESSAGE_BROKER=RabbitMQ" \
  -e "SMARTSUITE_RABBITMQ_HOST=smart-suite-rabbitmq" \
  -e "SMARTSUITE_RABBITMQ_USERNAME=guest" \
  -e "SMARTSUITE_RABBITMQ_PASSWORD=guest" \
  -e "SMARTSUITE_MANAGER_DATABASE_CONNECTION_STRING=User ID=smartsuite;Password=smartsuite;Server=smart-suite-job-manager-db;Port=5432;Database=smartsuite;Maximum Pool Size=50;Timeout=30;" \
  -e "SMARTSUITE_STORAGE_TYPE=HostFileSystem" \
  -e "SMARTSUITE_ENCRYPTION_KEY=${SMARTSUITE_ENCRYPTION_KEY}" \
  -e "SMARTSUITE_LICENSE_KEY=${SMARTSUITE_LICENSE_KEY}" \
  -v smart-suite-storage:/app/storage_folder \
  -v smart-suite-logs:/app/logs \
  "pdftoolsag/smart-suite-job-manager:${VERSION}"

echo "Manager started at http://localhost:9982"
echo "Swagger UI: http://localhost:9982/swagger"
