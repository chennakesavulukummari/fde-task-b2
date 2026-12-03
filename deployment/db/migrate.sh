
#!/bin/bash

set -Eeuo pipefail

# ==========================================
# Job Portal - Database Migration Script
# Database: Amazon RDS MySQL
# Migration Tool: Alembic
# ==========================================

APP_DIR="/opt/jobportal-api"
VENV_DIR="$APP_DIR/venv"
ALEMBIC="$VENV_DIR/bin/alembic"

echo "======================================"
echo " Job Portal Database Migration"
echo "======================================"

# Validate application directory
if [ ! -d "$APP_DIR" ]; then
    echo "ERROR: Application directory not found"
    exit 1
fi

# Validate Alembic installation
if [ ! -x "$ALEMBIC" ]; then
    echo "ERROR: Alembic is not installed"
    exit 1
fi

cd "$APP_DIR"

# Validate database configuration
if [ -z "${DATABASE_URL:-}" ]; then
    echo "ERROR: DATABASE_URL is not configured"
    exit 1
fi

# Test database connectivity
echo "Checking database connectivity..."

"$VENV_DIR/bin/python" - <<'PY'
import os
from sqlalchemy import create_engine, text

engine = create_engine(
    os.environ["DATABASE_URL"],
    pool_pre_ping=True
)

with engine.connect() as connection:
    connection.execute(text("SELECT 1"))

print("Database connection successful")
PY

# Display current migration revision
echo "Checking current database revision..."
"$ALEMBIC" current

# Apply pending migrations
echo "Applying database migrations..."
"$ALEMBIC" upgrade head

# Verify migration
echo "Verifying database revision..."
"$ALEMBIC" current

echo "======================================"
echo " Database migration completed!"
echo "======================================"
