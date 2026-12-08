#!/usr/bin/env bash
set -eo pipefail

service=${1:?Set a chart name}
env_file="./env/$service.env"
if [[ "$service" == jupyter-hub ]]; then
    env_file=./env/jupyter.env
fi

set -a
if [[ "$service" == nginx || "$service" == opensearch-dashboards ]]; then
    . ./env/opensearch.env
fi
if [ "$service" = nginx ]; then
    . ./env/opensearch-dashboards.env
    . ./env/ocr_service.env
    : "${NGINX_DOCKER_CPU_MIN:=1}" "${NGINX_DOCKER_CPU_MAX:=1}" "${NGINX_DOCKER_RAM:=512M}"
    if [ -f "$env_file" ] && [ -f ./env/nifi.env ]; then . ./env/nifi.env; fi
    [ -f "$env_file" ] || env_file=./env/nifi.env
fi
. "$env_file"
set +a

case "$service" in
    nifi)
        node_setting=NIFI_K3S_WHITELIST
        export NIFI_K3S_ALLOWED_NODES='[]'
        local_assets_path=${NIFI_K3S_LOCAL_ASSETS_PATH:-}
        local_assets_path=${local_assets_path//\'/\'\'}
        export NIFI_K3S_LOCAL_ASSETS_PATH_YAML="'$local_assets_path'"
        export NIFI_K3S_FLOWFILE_VOLUME_SIZE="${NIFI_K3S_FLOWFILE_VOLUME_SIZE:-20Gi}"
        export NIFI_K3S_CONTENT_VOLUME_SIZE="${NIFI_K3S_CONTENT_VOLUME_SIZE:-100Gi}"
        export NIFI_K3S_PROVENANCE_VOLUME_SIZE="${NIFI_K3S_PROVENANCE_VOLUME_SIZE:-50Gi}"
        export NIFI_K3S_DATABASE_VOLUME_SIZE="${NIFI_K3S_DATABASE_VOLUME_SIZE:-5Gi}"
        export NIFI_K3S_STATE_VOLUME_SIZE="${NIFI_K3S_STATE_VOLUME_SIZE:-5Gi}"
        export NIFI_K3S_CONF_VOLUME_SIZE="${NIFI_K3S_CONF_VOLUME_SIZE:-5Gi}"
        export NIFI_K3S_STORAGE_CLASS_YAML=null
        if [ -n "${NIFI_K3S_STORAGE_CLASS:-}" ]; then
            printf -v NIFI_K3S_STORAGE_CLASS_YAML '"%s"' "$NIFI_K3S_STORAGE_CLASS"
        fi
        ;;
    opensearch)
        node_setting=OPENSEARCH_K3S_BLACKLIST
        export OPENSEARCH_K3S_NODE_AFFINITY='{}'
        export OPENSEARCH_K3S_VOLUME_SIZE="${OPENSEARCH_K3S_VOLUME_SIZE:-8Gi}"
        ;;
    *) node_setting= ;;
esac

if [ -n "$node_setting" ]; then
    node_list="${!node_setting}"
    IFS=$' ,\t' read -r -a nodes <<< "${node_list//$'\n'/ }"
    if (( ${#nodes[@]} )); then
        node_label='[a-z0-9]([a-z0-9-]*[a-z0-9])?'
        for node in "${nodes[@]}"; do
            if [[ ${#node} -gt 253 || ! "$node" =~ ^$node_label([.]$node_label)*$ ]]; then
                printf 'Invalid Kubernetes node name in %s: %s\n' "$node_setting" "$node" >&2
                exit 1
            fi
        done
        if [ "$service" = nifi ]; then
            printf -v names '"%s",' "${nodes[@]}"
            NIFI_K3S_ALLOWED_NODES="[${names%,}]"
        else
            printf -v fields '{key: metadata.name, operator: NotIn, values: ["%s"]},' "${nodes[@]}"
            OPENSEARCH_K3S_NODE_AFFINITY="{requiredDuringSchedulingIgnoredDuringExecution: {nodeSelectorTerms: [{matchFields: [${fields%,}]}]}}"
        fi
    fi
fi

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
