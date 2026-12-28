#!/usr/bin/env bash
set -euo pipefail

service=${1:-}
case "$service" in
    opensearch|opensearch-dashboards) ;;
    *) printf '%s\n' 'Specify opensearch or opensearch-dashboards.' >&2; exit 2 ;;
esac

CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.."
source ./env/general.env
# shellcheck source=../../env/authentication.env
source "${COGSTACK_AUTH_ENV_FILE:-./env/authentication.env}"
namespace="${KUBE_NAMESPACE:?}"
if [[ "$service" == opensearch ]]; then
    bootstrap=$(kubectl -n "$namespace" get secret opensearch-security-bootstrap --ignore-not-found -o name)
    if [[ -n "$bootstrap" ]]; then
        printf '%s\n' "$bootstrap already exists."
        exit 0
    fi
fi

: "${OPENSEARCH_KIBANA_USER:?}" "${OPENSEARCH_KIBANA_PASSWORD:?}"

if [[ "$service" == opensearch ]]; then
    policy=charts/opensearch/security
    internal_users=$(
        printf '_meta:\n  type: internalusers\n  config_version: 2\n'
        users=("$OPENSEARCH_KIBANA_USER" nifi cogstack_pipeline cogstack_user admin)
        passwords=("$OPENSEARCH_KIBANA_PASSWORD" "${OPENSEARCH_NIFI_PASSWORD:-}"
            "${OPENSEARCH_PIPELINE_PASSWORD:-}" "${OPENSEARCH_ANALYST_PASSWORD:-}" "${OPENSEARCH_ADMIN_PASSWORD:-}")
        for i in "${!users[@]}"; do
            [[ -n "${passwords[i]}" ]] || continue
            entry=$(printf '%s\n' "${passwords[i]}" | htpasswd -nBi -C 10 -- "${users[i]}") || exit 1
            printf '%s:\n  hash: "%s"\n' "${users[i]}" "${entry#*:}"
        done
    )
    roles_mapping=$(cat "$policy/roles_mapping.yml")
    if [[ -n ${OPENSEARCH_ADMIN_PASSWORD:-} ]]; then
        roles_mapping+=$'\n\nall_access:\n  users: [admin]\n'
    fi
    kubectl -n "$namespace" create secret generic opensearch-security-bootstrap \
        --from-literal="internal_users.yml=$internal_users" \
        --from-file="roles.yml=$policy/roles.yml" \
        --from-literal="roles_mapping.yml=$roles_mapping" \
        --from-file="tenants.yml=$policy/tenants.yml"
    exit
fi

existing=$(kubectl -n "$namespace" get secret dashboards-auth --ignore-not-found -o json)
DASHBOARDS_COOKIE_DATA=$(jq -r '.data.cookie // ""' <<< "$existing")
if [[ -z "$DASHBOARDS_COOKIE_DATA" ]]; then
    cookie=$(openssl rand -hex 16)
    DASHBOARDS_COOKIE_DATA=$(printf '%s' "$cookie" | openssl base64 -A)
fi
export OPENSEARCH_KIBANA_USER OPENSEARCH_KIBANA_PASSWORD DASHBOARDS_COOKIE_DATA

manifest=$(jq -s '.[0] | {
    apiVersion: "v1", kind: "Secret", type: "Opaque",
    metadata: {name: "dashboards-auth", resourceVersion: .metadata.resourceVersion},
    data: {
        username: (env.OPENSEARCH_KIBANA_USER | @base64),
        password: (env.OPENSEARCH_KIBANA_PASSWORD | @base64),
        cookie: env.DASHBOARDS_COOKIE_DATA
    }
}' <<< "$existing")
if [[ -z "$existing" ]]; then
    kubectl -n "$namespace" create -f - <<< "$manifest"
else
    kubectl -n "$namespace" patch secret dashboards-auth --type=merge --patch-file=/dev/stdin <<< "$manifest"
fi
