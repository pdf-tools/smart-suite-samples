#!/usr/bin/env bash
# =============================================================================
# Start Smart Suite HITL Web UI
# =============================================================================
set -euo pipefail

VERSION="${VERSION:-2.0.0}"
NETWORK="smart-suite-network"
HITL_WEB_PORT="${HITL_WEB_PORT:-3000}"

docker network inspect "$NETWORK" >/dev/null 2>&1 || \
  docker network create "$NETWORK"

echo "Starting Smart Suite HITL Web UI..."
docker run -d \
  --name smart-suite-hitl \
  --network "$NETWORK" \
  --restart unless-stopped \
  -p "${HITL_WEB_PORT}:8080" \
  -e "SMARTSUITE_ORCHESTRATOR_URL=http://smart-suite-orchestrator:9983" \
  --health-cmd 'wget -qO- http://127.0.0.1:8080/ > /dev/null || exit 1' \
  --health-interval 10s \
  --health-timeout 10s \
  --health-start-period 20s \
  --health-retries 12 \
  "pdftoolsag/smart-suite-hitl:${VERSION}"

echo "HITL Web UI started at http://localhost:${HITL_WEB_PORT}"
