#!/usr/bin/env bash
set -euo pipefail

# Deploy Grafana + Prometheus monitoring stack
# Usage: deploy.sh [install_path]
# Example: deploy.sh /opt/platform/monitoring

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_PATH="${1:-.}"
COMPOSE_FILE="${SCRIPT_DIR}/compose.yaml"
PROMETHEUS_CONFIG="${SCRIPT_DIR}/prometheus.yml"
GRAFANA_PROVISIONING="${SCRIPT_DIR}/provisioning"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting Grafana + Prometheus deployment..."

# Ensure monitoring directory exists
install -d -m 0755 "${INSTALL_PATH}"

# Ensure networks exist
if ! docker network inspect platform-app-egress >/dev/null 2>&1; then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] Creating platform-app-egress network..."
  docker network create platform-app-egress --driver bridge
fi

if ! docker network inspect platform-monitoring >/dev/null 2>&1; then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] Creating platform-monitoring network..."
  docker network create platform-monitoring --internal --driver bridge
fi

# Copy files to persistent location
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Installing Grafana configuration..."
install -d -m 0755 "${INSTALL_PATH}/grafana"
cp "${COMPOSE_FILE}" "${INSTALL_PATH}/grafana/compose.yaml"
cp "${PROMETHEUS_CONFIG}" "${INSTALL_PATH}/grafana/prometheus.yml"
cp -r "${GRAFANA_PROVISIONING}" "${INSTALL_PATH}/grafana/" || true

# Set proper permissions
chmod 0644 "${INSTALL_PATH}/grafana/compose.yaml"
chmod 0644 "${INSTALL_PATH}/grafana/prometheus.yml"
find "${INSTALL_PATH}/grafana/provisioning" -type f -exec chmod 0644 {} \;

# Stop old monitoring container if it exists
if docker ps --format "table {{.Names}}" | grep -q "^platform-monitoring$"; then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] Stopping old monitoring container..."
  docker stop platform-monitoring 2>/dev/null || true
  sleep 2
fi

# Change to the monitoring directory
cd "${INSTALL_PATH}/grafana"

# Stop and remove existing Grafana stack if running
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Stopping existing Grafana stack..."
docker compose -f compose.yaml down --remove-orphans 2>/dev/null || true
sleep 2

# Set environment variables with defaults
export GF_SECURITY_ADMIN_USER="${GF_SECURITY_ADMIN_USER:-admin}"
export GF_SECURITY_ADMIN_PASSWORD="${GF_SECURITY_ADMIN_PASSWORD:-admin}"
export GF_USERS_ALLOW_SIGN_UP="false"
export GF_ANALYTICS_CHECK_FOR_UPDATES="false"
export GF_ANALYTICS_REPORTING_ENABLED="false"

# Start new Grafana stack
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting Grafana + Prometheus stack..."
docker compose -f compose.yaml up -d

# Wait for containers to start
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Waiting for containers to be ready..."
sleep 5

# Health check: Prometheus
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Checking Prometheus health..."
MAX_ATTEMPTS=60
ATTEMPT=0
while [ $ATTEMPT -lt $MAX_ATTEMPTS ]; do
  if docker exec platform-prometheus curl -sf http://localhost:9090/-/healthy >/dev/null 2>&1; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ✓ Prometheus is healthy"
    break
  fi
  ATTEMPT=$((ATTEMPT + 1))
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] Attempt $ATTEMPT/$MAX_ATTEMPTS: Prometheus not ready yet..."
  sleep 2
done

if [ $ATTEMPT -eq $MAX_ATTEMPTS ]; then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: Prometheus failed to become healthy" >&2
  docker compose -f compose.yaml logs prometheus
  exit 1
fi

# Health check: Grafana
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Checking Grafana health..."
ATTEMPT=0
while [ $ATTEMPT -lt $MAX_ATTEMPTS ]; do
  if docker exec platform-grafana curl -sf http://localhost:3000/api/health >/dev/null 2>&1; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ✓ Grafana is healthy"
    break
  fi
  ATTEMPT=$((ATTEMPT + 1))
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] Attempt $ATTEMPT/$MAX_ATTEMPTS: Grafana not ready yet..."
  sleep 2
done

if [ $ATTEMPT -eq $MAX_ATTEMPTS ]; then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: Grafana failed to become healthy" >&2
  docker compose -f compose.yaml logs grafana
  exit 1
fi

# Verify metrics are being scraped
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Verifying metrics collection..."
METRICS=$(curl -s http://127.0.0.1:9090/api/v1/targets 2>/dev/null | grep -c '"health":"up"' || echo "0")
if [ "$METRICS" -gt 0 ]; then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] ✓ Prometheus targets active: $METRICS"
else
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] WARNING: No active Prometheus targets yet, will retry in metrics collection"
fi

# Show container status
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Final container status:"
docker compose -f compose.yaml ps

echo "[$(date '+%Y-%m-%d %H:%M:%S')] ✓ Grafana + Prometheus deployment complete!"
echo ""
echo "Access Grafana at: http://localhost:3000"
echo "Access Prometheus at: http://localhost:9090"
echo ""
