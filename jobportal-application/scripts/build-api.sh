#!/usr/bin/env bash
# Layer-3 CI: Validate API code, package jobportal-api.zip, and push versioned artifact to S3.
set -euo pipefail

LAYER3_DIR="$(cd "$(dirname "$0")/.." && pwd)"
source "$LAYER3_DIR/config.env"
: "${ARTIFACT_BUCKET:?ARTIFACT_BUCKET required}"

COMMIT_HASH="$(echo "${CODEBUILD_RESOLVED_SOURCE_VERSION:-$(git rev-parse --short HEAD 2>/dev/null || echo local)}" | cut -c 1-7)"
RELEASE_VERSION="${RELEASE_VERSION:-$(date -u +%Y%m%d-%H%M%S)-${COMMIT_HASH}}"

echo "== Validating Layer-3 API Code (Release: $RELEASE_VERSION) =="
python3 -m venv /tmp/jobportal-api-venv
/tmp/jobportal-api-venv/bin/pip install --quiet -r "$LAYER3_DIR/api/requirements.txt"
/tmp/jobportal-api-venv/bin/python -m py_compile "$LAYER3_DIR/api/app.py"
(
  cd "$LAYER3_DIR/api"
  /tmp/jobportal-api-venv/bin/python -c "import app; routes = [r.path for r in app.app.routes]; print('routes:', routes); assert '/health' in routes and '/api/health' in routes"
)
bash -n "$LAYER3_DIR/deployment/common.sh" "$LAYER3_DIR/deployment/api/deploy.sh"

echo "== Packaging API Artifact =="
DIST_DIR="$LAYER3_DIR/dist/api"
rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"
find "$LAYER3_DIR/api" -name __pycache__ -type d -prune -exec rm -rf {} +

(
  cd "$LAYER3_DIR"
  zip -qr "$DIST_DIR/jobportal-api.zip" api deployment/common.sh deployment/api/deploy.sh
)
( cd "$DIST_DIR" && sha256sum jobportal-api.zip > SHA256SUMS )
cat > "$DIST_DIR/manifest.json" <<EOF
{"component":"api","application":"${APPLICATION}","environment":"${ENVIRONMENT}","version":"${RELEASE_VERSION}","commit":"${COMMIT_HASH}","built_at":"$(date -u +%FT%TZ)"}
EOF

S3_RELEASE_PATH="s3://${ARTIFACT_BUCKET}/${ARTIFACT_PREFIX}/api/releases/${RELEASE_VERSION}"
echo "== Uploading API Artifact to ${S3_RELEASE_PATH}/ =="
aws s3 cp "$DIST_DIR/" "${S3_RELEASE_PATH}/" --recursive --region "$AWS_REGION"
printf '%s\n' "$RELEASE_VERSION" | aws s3 cp - "s3://${ARTIFACT_BUCKET}/${ARTIFACT_PREFIX}/api/LATEST" --region "$AWS_REGION"
echo "Published API release: $RELEASE_VERSION"
