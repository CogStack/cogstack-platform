#!/usr/bin/env bash
set -euo pipefail

# In this disposable cluster, use pgsql's initial database and login for Trainer.
source deployment/env/medcat-trainer.env
source deployment/env/authentication.env
MEDCAT_TRAINER_DB_PASSWORD=$(openssl rand -hex 24)
export MEDCAT_TRAINER_DB_PASSWORD
make -C deployment certs-pgsql
make -C deployment k3s-load-certs pgsql
POSTGRES_INGEST_USER="$MEDCAT_TRAINER_DB_USER" POSTGRES_INGEST_PASSWORD="$MEDCAT_TRAINER_DB_PASSWORD" \
    make -C deployment k3s-load-auth pgsql
make -C deployment install pgsql HELM_VALUES=- HELM_TIMEOUT=5m <<YAML
database: "$MEDCAT_TRAINER_DB_NAME"
YAML

make -C deployment install medcat-trainer HELM_VALUES=- HELM_TIMEOUT=15m <<YAML
service: {port: ${TRAINER_PORT:-8001}}
YAML
helm test medcat-trainer --logs --timeout 2m
