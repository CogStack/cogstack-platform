#!/usr/bin/env bash
set -euo pipefail

docker build -t cogstacksystems/nginx:smoke apps/nginx
kind load docker-image cogstacksystems/nginx:smoke --name "$KIND_CLUSTER"
make -C deployment install nginx HELM_VALUES=- HELM_TIMEOUT=5m <<YAML
image: {tag: smoke, pullPolicy: Never}
ingress: {enabled: false}
service: {type: ClusterIP}
trainer: {port: ${MCTRAINER_PORT:-8001}}
YAML
