#!/usr/bin/env bash
# =============================================================================
# Start Smart Suite Orchestrator
# =============================================================================
set -euo pipefail

: "${SMARTSUITE_LICENSE_KEY:?Error: SMARTSUITE_LICENSE_KEY is not set}"
: "${SMARTSUITE_JWT_SECRET:?Error: SMARTSUITE_JWT_SECRET is not set}"

VERSION="${VERSION:-2.0.0}"
NETWORK="smart-suite-network"

docker network inspect "$NETWORK" >/dev/null 2>&1 || \
  docker network create "$NETWORK"

# No --health-cmd: the image ships a shell-free HEALTHCHECK, and --health-cmd would force /bin/sh, which the image lacks.
echo "Starting Smart Suite Orchestrator..."
docker run -d \
  --name smart-suite-orchestrator \
  --network "$NETWORK" \
  --restart unless-stopped \
  -p 9983:9983 \
  -e "SMARTSUITE_MANAGER_URL=http://smart-suite-job-manager:9982/" \
  -e "SMARTSUITE_ORCHESTRATOR_DATABASE_CONNECTION_STRING=User ID=smartsuite;Password=smartsuite;Server=smart-suite-orchestrator-db;Port=5432;Database=smartsuite;Maximum Pool Size=50;Timeout=30;" \
  -e "SMARTSUITE_JWT_SECRET=${SMARTSUITE_JWT_SECRET}" \
  -e "SMARTSUITE_LICENSE_KEY=${SMARTSUITE_LICENSE_KEY}" \
  -v smart-suite-logs:/app/logs \
  "pdftoolsag/smart-suite-orchestrator:${VERSION}"

echo "Orchestrator started at http://localhost:9983"
echo "Swagger UI: http://localhost:9983/swagger"
echo ""
echo "Default login: admin@example.com / Admin@1234!Tmp (password change suggested on first login)"
