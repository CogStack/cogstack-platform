#!/bin/bash

# Enable strict mode (without -e to avoid exit-on-error)
set -uo pipefail

echo "🔧 Running $(basename "$0")..."

set -a

ENV_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/./env/"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

env_files=(
            "${OCR_SERVICE_ENV_FILE_PATH_GENERAL:-${COGSTACK_GENERAL_ENV_FILE:-$REPO_ROOT/deployment/env/general.env}}"
            "${OCR_SERVICE_ENV_FILE_PATH_CONFIG_FULL_OCR:-${ENV_DIR}ocr_service.env}"
          )

for env_file in "${env_files[@]}"; do
  if [ -f "$env_file" ]; then
    echo "✅ Sourcing $env_file"
    # shellcheck disable=SC1090
    source "$env_file"
  else
    echo "⚠️ Skipping missing env file: $env_file"
  fi
done

# For nginx vars / Docker Compose templating support
export DOLLAR="$"

# Disable auto-export
set +a

# Restore safe defaults for interactive/dev shell
set +u
set +o pipefail
