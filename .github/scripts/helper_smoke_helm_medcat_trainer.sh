#!/usr/bin/env bash
set -euo pipefail

MEDCAT_TRAINER_DB_PASSWORD=$(openssl rand -hex 24)
export MEDCAT_TRAINER_DB_PASSWORD
make -C deployment certs-pgsql
make -C deployment k3s-load-certs pgsql
make -C deployment k3s-load-auth pgsql
make -C deployment install pgsql HELM_TIMEOUT=5m

source deployment/env/medcat-trainer.env
make -C deployment install medcat-trainer HELM_VALUES=- HELM_TIMEOUT=15m <<YAML
service: {port: $MCTRAINER_PORT}
nginx: {image: {tag: "$MEDCAT_TRAINER_NGINX_IMAGE_TAG"}}
YAML
helm test medcat-trainer --logs --timeout 2m
