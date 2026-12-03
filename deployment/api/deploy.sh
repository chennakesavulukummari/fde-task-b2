#!/bin/bash

set -e

APP_DIR="/opt/jobportal-api"

mkdir -p "$APP_DIR"

# Extract application
unzip -o /tmp/jobportal-api.zip -d "$APP_DIR"

# Create Python virtual environment
python3 -m venv "$APP_DIR/venv"

# Install dependencies
"$APP_DIR/venv/bin/pip" install --upgrade pip
"$APP_DIR/venv/bin/pip" install \
    -r "$APP_DIR/requirements.txt"

# Restart API service
systemctl restart jobportal-api

systemctl status jobportal-api --no-pager

echo "API deployment completed"