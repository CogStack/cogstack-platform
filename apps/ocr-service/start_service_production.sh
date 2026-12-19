#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Use the activated virtual environment or the image's /opt/venv.
VIRTUAL_ENV=${VIRTUAL_ENV:-/opt/venv}
if [[ -x "$VIRTUAL_ENV/bin/gunicorn" ]]; then
  export VIRTUAL_ENV
  export PATH="$VIRTUAL_ENV/bin:$PATH"
  gunicorn=("$VIRTUAL_ENV/bin/gunicorn")
else
  # Local runs without a virtual environment use the newest available Python.
  for python in python3.14 python3.13 python3.12 python3.11 python3; do
    if command -v "$python" >/dev/null; then
      break
    fi
  done
  gunicorn=("$python" -m gunicorn)
fi

# The OCR application reads these settings too.
export OCR_SERVICE_PORT="${OCR_SERVICE_PORT:-8090}"
export OCR_WEB_SERVICE_WORKERS="${OCR_WEB_SERVICE_WORKERS:-1}"
export OCR_SERVICE_LOG_LEVEL="${OCR_SERVICE_LOG_LEVEL:-20}"

exec "${gunicorn[@]}" wsgi:app \
  --bind "${OCR_SERVICE_HOST:-0.0.0.0}:$OCR_SERVICE_PORT" \
  --worker-class "${OCR_SERVICE_WORKER_CLASS:-sync}" \
  --workers "$OCR_WEB_SERVICE_WORKERS" \
  --threads 1 \
  --access-logfile "${OCR_SERVICE_GUNICORN_LOG_FILE_PATH:--}" \
  --log-level "${OCR_SERVICE_GUNICORN_LOG_LEVEL:-info}" \
  --max-requests "${OCR_SERVICE_GUNICORN_MAX_REQUESTS:-50000}" \
  --max-requests-jitter "${OCR_SERVICE_GUNICORN_MAX_REQUESTS_JITTER:-5000}" \
  --timeout "${OCR_SERVICE_GUNICORN_TIMEOUT:-300}" \
  --graceful-timeout "${OCR_SERVICE_GUNICORN_GRACEFUL_TIMEOUT:-30}" \
  "$@"
