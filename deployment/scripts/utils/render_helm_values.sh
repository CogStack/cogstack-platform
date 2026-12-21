#!/usr/bin/env bash
set -eo pipefail

service=${1:?Set a chart name}
env_file="./env/$service.env"

set -a
if [[ "$service" == nginx || "$service" == opensearch-dashboards ]]; then
    . ./env/opensearch.env
fi
if [[ "$service" == nginx ]]; then
    # Read backend ports first. Gateway settings come from nginx.env below.
    . ./env/nifi.env
    . ./env/opensearch-dashboards.env
    . ./env/ocr-service.env
fi
. "$env_file"
set +a

# Return a Kubernetes affinity object as inline JSON for the YAML template.
render_affinity() {
    local whitelist="${1}_K3S_WHITELIST" blacklist="${1}_K3S_BLACKLIST"
    local setting operator
    if [[ -n "${!whitelist}" && -n "${!blacklist}" ]]; then
        printf 'Set only one of %s and %s.\n' "$whitelist" "$blacklist" >&2
        return 1
    elif [[ -n "${!whitelist}" ]]; then
        setting=$whitelist
        operator=In
    elif [[ -n "${!blacklist}" ]]; then
        setting=$blacklist
        operator=NotIn
    else
        echo '{}'
        return
    fi

    jq -cn --arg setting "$setting" --arg list "${!setting}" --arg operator "$operator" \
        --argjson replicas "${2:-1}" '
        $list | split(",") | map(gsub("^[ \t]+|[ \t]+$"; ""))
        | map(if test("\\A[a-zA-Z0-9]([-a-zA-Z0-9_.]{0,61}[a-zA-Z0-9])?\\z") then .
              else error("Invalid kubernetes.io/hostname label in \($setting): \(tojson)") end)
        | if $operator == "In" and (unique | length) < $replicas then
            error("\($setting) needs at least \($replicas) distinct hostnames for \($replicas) replicas")
          else . end
        | {key: "kubernetes.io/hostname", operator: $operator, values: .}
        | {nodeAffinity: {requiredDuringSchedulingIgnoredDuringExecution: {
            nodeSelectorTerms: [{matchExpressions: [.]}]
          }}}
    '
}

case "$service" in
    nifi)
        NIFI_K3S_AFFINITY=$(render_affinity NIFI)
        export NIFI_K3S_AFFINITY
        local_assets_path=${NIFI_K3S_LOCAL_ASSETS_PATH:-}
        local_assets_path=${local_assets_path//\'/\'\'}
        export NIFI_K3S_LOCAL_ASSETS_PATH_YAML="'$local_assets_path'"
        export NIFI_K3S_STORAGE_CLASS_YAML=null
        if [ -n "${NIFI_K3S_STORAGE_CLASS:-}" ]; then
            printf -v NIFI_K3S_STORAGE_CLASS_YAML '"%s"' "$NIFI_K3S_STORAGE_CLASS"
        fi
        ;;
    opensearch)
        # The upstream chart takes nodeAffinity separately from pod anti-affinity.
        OPENSEARCH_K3S_NODE_AFFINITY=$(render_affinity OPENSEARCH "$OPENSEARCH_K3S_REPLICA_COUNT" |
            jq -c '.nodeAffinity // {}')
        export OPENSEARCH_K3S_NODE_AFFINITY
        ;;
esac

chart="charts/$service"
template="$chart/values.env.yaml"
variables=$(envsubst --variables "$(cat "$template")")
for name in $variables; do
    if [ "$name" = OPENSEARCH_K3S_STORAGE_CLASS ]; then continue; fi
    value="${!name:?Set $name in $env_file before rendering}"
    if [[ "$name" == *_DOCKER_RAM && "$value" =~ ^([0-9]+([.][0-9]+)?)([kmgtp])[bB]?$ ]]; then
        unit=$(printf '%s' "${BASH_REMATCH[3]}" | tr kmgtp KMGTP)
        export "$name=${BASH_REMATCH[1]}${unit}i"
    fi
done

tmp=$(mktemp -d "$chart/.values.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
envsubst < "$template" > "$tmp/values.yaml"
mv -- "$tmp/values.yaml" "$chart/values.yaml"
