#!/usr/bin/env bash
set -euo pipefail

CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.."
source ./env/general.env
# shellcheck source=../../env/authentication.env
source "${COGSTACK_AUTH_ENV_FILE:-./env/authentication.env}"

: "${KUBE_NAMESPACE:?Set KUBE_NAMESPACE}" \
  "${NIFI_SINGLE_USER_CREDENTIALS_USERNAME:?Set NIFI_SINGLE_USER_CREDENTIALS_USERNAME}" \
  "${NIFI_SINGLE_USER_CREDENTIALS_PASSWORD:?Set NIFI_SINGLE_USER_CREDENTIALS_PASSWORD}"

# Only a new Secret needs a flow encryption key. Login changes must never rotate it.
version=$(kubectl -n "$KUBE_NAMESPACE" get secret nifi-auth --ignore-not-found -o json |
    jq -r 'if (.data.NIFI_SENSITIVE_PROPS_KEY | length) > 0 then .metadata.resourceVersion
           else error("Restore the missing NIFI_SENSITIVE_PROPS_KEY in nifi-auth") end')
export NIFI_SINGLE_USER_CREDENTIALS_USERNAME NIFI_SINGLE_USER_CREDENTIALS_PASSWORD
login=$(jq -n '{stringData: {
    SINGLE_USER_CREDENTIALS_USERNAME: env.NIFI_SINGLE_USER_CREDENTIALS_USERNAME,
    SINGLE_USER_CREDENTIALS_PASSWORD: env.NIFI_SINGLE_USER_CREDENTIALS_PASSWORD
}}')
if [[ -n "$version" ]]; then
    jq --arg version "$version" '.metadata.resourceVersion = $version' <<< "$login" |
        kubectl -n "$KUBE_NAMESPACE" patch secret nifi-auth --type=merge --patch-file=/dev/stdin
else
    : "${NIFI_SENSITIVE_PROPS_KEY:?Set NIFI_SENSITIVE_PROPS_KEY}"
    export NIFI_SENSITIVE_PROPS_KEY
    jq '. + {apiVersion: "v1", kind: "Secret", metadata: {name: "nifi-auth"}}
        | .stringData.NIFI_SENSITIVE_PROPS_KEY = env.NIFI_SENSITIVE_PROPS_KEY' <<< "$login" |
        kubectl -n "$KUBE_NAMESPACE" create -f -
fi
