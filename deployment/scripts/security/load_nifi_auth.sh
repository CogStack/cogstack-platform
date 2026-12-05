#!/usr/bin/env bash
set -euo pipefail

CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.."
source ./env/general.env
source ./env/authentication.env

: "${KUBE_NAMESPACE:?Set KUBE_NAMESPACE}" \
  "${NIFI_SINGLE_USER_CREDENTIALS_USERNAME:?Set NIFI_SINGLE_USER_CREDENTIALS_USERNAME}" \
  "${NIFI_SINGLE_USER_CREDENTIALS_PASSWORD:?Set NIFI_SINGLE_USER_CREDENTIALS_PASSWORD}" \
  "${NIFI_SENSITIVE_PROPS_KEY:?Set NIFI_SENSITIVE_PROPS_KEY}"

kubectl -n "$KUBE_NAMESPACE" create secret generic nifi-auth \
    --from-literal="SINGLE_USER_CREDENTIALS_USERNAME=$NIFI_SINGLE_USER_CREDENTIALS_USERNAME" \
    --from-literal="SINGLE_USER_CREDENTIALS_PASSWORD=$NIFI_SINGLE_USER_CREDENTIALS_PASSWORD" \
    --from-literal="NIFI_SENSITIVE_PROPS_KEY=$NIFI_SENSITIVE_PROPS_KEY" \
    --dry-run=client -o yaml |
    kubectl -n "$KUBE_NAMESPACE" apply -f -
