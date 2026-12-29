#!/usr/bin/env bash
set -euo pipefail

MEDCAT_TRAINER_DB_PASSWORD=$(openssl rand -hex 24)
export MEDCAT_TRAINER_DB_PASSWORD
make -C deployment certs-pgsql
make -C deployment k3s-load-certs pgsql
make -C deployment k3s-load-auth pgsql
make -C deployment install pgsql HELM_TIMEOUT=5m

make -C deployment install medcat-trainer HELM_VALUES=- HELM_TIMEOUT=15m <<YAML
service: {port: ${TRAINER_PORT:-8001}}
YAML
helm test medcat-trainer --logs --timeout 2m
