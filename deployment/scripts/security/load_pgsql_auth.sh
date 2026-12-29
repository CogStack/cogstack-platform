#!/usr/bin/env bash
set -euo pipefail

CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.."
source ./env/general.env
# shellcheck source=../../env/authentication.env
source "${COGSTACK_AUTH_ENV_FILE:-./env/authentication.env}"
: "${KUBE_NAMESPACE:?}" "${POSTGRES_INGEST_USER:?}" "${POSTGRES_INGEST_PASSWORD:?}"

export POSTGRES_INGEST_USER POSTGRES_INGEST_PASSWORD
jq -n '{
    apiVersion: "v1", kind: "Secret", type: "Opaque", metadata: {name: "pgsql-auth"},
    data: (env | {POSTGRES_INGEST_USER, POSTGRES_INGEST_PASSWORD} | map_values(@base64))
}' | kubectl -n "$KUBE_NAMESPACE" apply --server-side --field-manager=cogstack-auth -f -
