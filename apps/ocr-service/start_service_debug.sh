#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Only local debug runs load the app's env file.
if [[ -f ./env/ocr-service.env ]]; then
  set -a
  # Local runs use the project directory instead of the container mount.
  OCR_TMP_DIR="${OCR_TMP_DIR:-$PWD/tmp}"
  # shellcheck disable=SC1091
  source ./env/ocr-service.env
  set +a
fi

export OCR_SERVICE_GUNICORN_LOG_LEVEL=debug
exec ./start_service_production.sh --reload
