#!/usr/bin/env bash
# Runs ON each Layer-2 API ASG EC2 instance (via SSM).
# Usage: deploy.sh <release_dir>
# Required env: DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD_B64, APP_VERSION
set -euo pipefail

RELEASE_DIR="${1:?release_dir argument required}"
source "$RELEASE_DIR/deployment/common.sh"

: "${DB_HOST:?DB_HOST required}"
: "${DB_USER:?DB_USER required}"
: "${DB_PASSWORD_B64:?DB_PASSWORD_B64 required}"
DB_PORT="${DB_PORT:-3306}"
DB_NAME="${DB_NAME:-jobportal}"
APP_DIR="/opt/jobportal-api"

wait_for_boot
apt_install python3 python3-venv python3-pip unzip curl

# Stop Layer-2 temporary health placeholder service so port 8000 is free for FastAPI
if systemctl list-unit-files | grep -q '^jobportal-health.service'; then
  log "Stopping temporary Layer-2 placeholder service (jobportal-health)"
  systemctl disable --now jobportal-health || true
fi

id jobportal >/dev/null 2>&1 || \
  useradd --system --home-dir "$APP_DIR" --shell /usr/sbin/nologin jobportal

log "Copying FastAPI application files to $APP_DIR"
mkdir -p "$APP_DIR"
install -m 0644 "$RELEASE_DIR/api/app.py"           "$APP_DIR/app.py"
install -m 0644 "$RELEASE_DIR/api/requirements.txt" "$APP_DIR/requirements.txt"

log "Writing $APP_DIR/.env (DB_HOST=${DB_HOST}, DB_NAME=${DB_NAME})"
DB_PASSWORD="$(printf '%s' "$DB_PASSWORD_B64" | base64 -d)"
umask 077
cat > "$APP_DIR/.env" <<EOF
DB_HOST=${DB_HOST}
DB_PORT=${DB_PORT}
DB_NAME=${DB_NAME}
DB_USER=${DB_USER}
DB_PASSWORD=${DB_PASSWORD}
APP_VERSION=${APP_VERSION:-1.0.0}
EOF
unset DB_PASSWORD
umask 022

log "Setting up Python virtual environment & installing dependencies"
[ -x "$APP_DIR/venv/bin/python" ] || python3 -m venv "$APP_DIR/venv"
"$APP_DIR/venv/bin/pip" install --quiet --upgrade pip
"$APP_DIR/venv/bin/pip" install --quiet -r "$APP_DIR/requirements.txt"

chown -R jobportal:jobportal "$APP_DIR"
chmod 600 "$APP_DIR/.env"

log "Installing and restarting systemd service jobportal-api"
install -m 0644 "$RELEASE_DIR/api/jobportal-api.service" /etc/systemd/system/jobportal-api.service
systemctl daemon-reload
systemctl enable jobportal-api
systemctl restart jobportal-api

log "Waiting for FastAPI health checks (/health and /api/health on :8000)"
for i in $(seq 1 30); do
  if curl -fs http://127.0.0.1:8000/health >/dev/null 2>&1; then
    echo
    curl -fsS http://127.0.0.1:8000/api/health
    echo
    log "API deployment completed successfully (version: ${APP_VERSION:-unknown})"
    exit 0
  fi
  sleep 2
done

log "API failed health check. Service status and recent journal logs:"
systemctl status jobportal-api --no-pager || true
journalctl -u jobportal-api -n 60 --no-pager || true
exit 1
