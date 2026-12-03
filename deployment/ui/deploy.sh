#!/bin/bash

set -e

APP_DIR="/var/www/jobportal"
TEMP_DIR="/tmp/jobportal-ui"

mkdir -p "$APP_DIR"
mkdir -p "$TEMP_DIR"

# Extract the frontend artifact
unzip -o /tmp/jobportal-ui.zip -d "$TEMP_DIR"

# Replace existing application
find "$APP_DIR" -mindepth 1 -delete
cp -a "$TEMP_DIR"/. "$APP_DIR"/

chown -R www-data:www-data "$APP_DIR"

nginx -t
systemctl reload nginx

echo "UI deployment completed"