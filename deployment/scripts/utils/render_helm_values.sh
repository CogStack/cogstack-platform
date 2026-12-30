#!/usr/bin/env bash
set -eo pipefail

service=${1:?Set a chart name}
env_file="./env/$service.env"
nifi_env_file=${COGSTACK_NIFI_ENV_FILE:-./env/nifi.env}
ocr_env_file=${COGSTACK_OCR_SERVICE_ENV_FILE:-./env/ocr-service.env}

set -a
if [[ "$service" == nifi || "$service" == nginx || "$service" == jupyter-hub || "$service" == medcat-trainer ]]; then
    # shellcheck source=../../env/general.env
    . "${COGSTACK_GENERAL_ENV_FILE:-./env/general.env}"
fi
if [[ "$service" == nifi ]]; then
    env_file=$nifi_env_file
elif [[ "$service" == ocr-service ]]; then
    env_file=$ocr_env_file
fi

if [[ "$service" == nginx || "$service" == opensearch-dashboards ]]; then
    . ./env/opensearch.env
fi
if [[ "$service" == nginx ]]; then
    # Read backend ports first. Gateway settings come from nginx.env below.
    # shellcheck source=../../env/nifi.env
    . "$nifi_env_file"
    . ./env/opensearch-dashboards.env
    . "$ocr_env_file"
    . ./env/medcat-trainer.env
elif [[ "$service" == medcat-trainer ]]; then
    . ./env/nginx.env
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

# Chart names map to the same prefix in the env file and values template.
prefix=$(printf '%s' "$service" | LC_ALL=C tr '[:lower:]-' '[:upper:]_')
minimum_hosts=1
if [[ "$service" == opensearch ]]; then
    # Hard pod anti-affinity requires a distinct hostname per replica.
    minimum_hosts=$OPENSEARCH_K3S_REPLICA_COUNT
fi
affinity=$(render_affinity "$prefix" "$minimum_hosts")
export "${prefix}_K3S_AFFINITY=$affinity"

case "$service" in
    pgsql)
        # PostgreSQL uses an empty value to disable TLS in Compose.
        if [[ -n "$POSTGRES_TLS" ]]; then POSTGRES_TLS=true; else POSTGRES_TLS=false; fi
        ;;
    medcat-service)
        MEDCAT_SERVICE_LOCAL_MODELS_PATH_YAML=$(jq -n '$ENV.MEDCAT_SERVICE_LOCAL_MODELS_PATH // ""')
        export MEDCAT_SERVICE_LOCAL_MODELS_PATH_YAML
        ;;
    medcat-trainer)
        export MEDCAT_TRAINER_OTLP_GRPC=false MEDCAT_TRAINER_OTLP_HTTP=false
        case "$OTEL_EXPORTER_OTLP_PROTOCOL" in
            grpc) MEDCAT_TRAINER_OTLP_GRPC=$MCT_ENABLE_TRACING ;;
            http/protobuf) MEDCAT_TRAINER_OTLP_HTTP=$MCT_ENABLE_TRACING ;;
            *) echo "Unsupported Trainer OTLP protocol: $OTEL_EXPORTER_OTLP_PROTOCOL" >&2; exit 1 ;;
        esac
        ;;
    ocr-service)
        # Flags can be empty or contain quotes. Encode them as a YAML string.
        OCR_SERVICE_TESSERACT_CUSTOM_CONFIG_FLAGS_YAML=$(jq -n '$ENV.OCR_SERVICE_TESSERACT_CUSTOM_CONFIG_FLAGS // ""')
        export OCR_SERVICE_TESSERACT_CUSTOM_CONFIG_FLAGS_YAML
        ;;
    nifi)
        local_assets_path=${NIFI_K3S_LOCAL_ASSETS_PATH:-}
        local_assets_path=${local_assets_path//\'/\'\'}
        export NIFI_K3S_LOCAL_ASSETS_PATH_YAML="'$local_assets_path'"
        export NIFI_K3S_STORAGE_CLASS_YAML=null
        if [ -n "${NIFI_K3S_STORAGE_CLASS:-}" ]; then
            printf -v NIFI_K3S_STORAGE_CLASS_YAML '"%s"' "$NIFI_K3S_STORAGE_CLASS"
        fi
        ;;
    opensearch)
        # The upstream chart cannot parse a digest-pinned tag as a semantic version.
        export OPENSEARCH_IMAGE_MAJOR="${OPENSEARCH_IMAGE_TAG%%.*}"
        # The upstream StatefulSet puts the parsed value inside another double-quoted string.
        OPENSEARCH_JAVA_OPTS_YAML=$(jq -n --arg opts "${OPENSEARCH_JAVA_OPTS:?}" '$opts | tojson | .[1:-1]')
        export OPENSEARCH_JAVA_OPTS_YAML

        # The upstream chart takes nodeAffinity separately from pod anti-affinity.
        OPENSEARCH_K3S_NODE_AFFINITY=$(jq -c '.nodeAffinity // {}' <<< "$affinity")
        export OPENSEARCH_K3S_NODE_AFFINITY
        ;;
    jupyter-hub)
        . ./env/nginx.env
        export JUPYTERHUB_OAUTH_CALLBACK_URL="${JUPYTERHUB_OAUTH_CALLBACK_URL:-https://${NGINX_JUPYTER_HOST}/hub/oauth_callback}"
        # Helm takes separate fields. A registry port may also contain a colon.
        for key in JUPYTER_HUB_DOCKER_IMAGE JUPYTER_HUB_SINGLEUSER_DOCKER_NOTEBOOK_IMAGE; do
            image=${!key}
            if [[ "${image##*/}" != *:* ]]; then image="$image:latest"; fi
            export "${key}_NAME=${image%:*}" "${key}_TAG=${image##*:}"
        done
        # The upstream chart ignores a zero timeout, so disable its culler explicitly.
        export JUPYTER_HUB_CULL_ENABLED=false
        if [ "$JUPYTER_HUB_NOTEBOOK_IDLE_TIMEOUT" -gt 0 ]; then export JUPYTER_HUB_CULL_ENABLED=true; fi
        # KubeSpawner takes a list of terms. The core deployments take a pod spec.
        JUPYTER_HUB_K3S_USER_TERMS=$(jq -c '
            .nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms // []
        ' <<< "$affinity")
        export JUPYTER_HUB_K3S_USER_TERMS
        export JUPYTER_HUB_K3S_CORE_POD_SPEC='{}'
        export JUPYTER_HUB_K3S_CORE_PURPOSE=prefer
        if [[ "$affinity" != '{}' ]]; then
            # Put the existing soft preference and our hard rule in one affinity field.
            JUPYTER_HUB_K3S_CORE_PURPOSE=ignore
            JUPYTER_HUB_K3S_CORE_POD_SPEC=$(jq -c '
                .nodeAffinity.preferredDuringSchedulingIgnoredDuringExecution = [{
                    weight: 100, preference: {matchExpressions: [
                        {key: "hub.jupyter.org/node-purpose", operator: "In", values: ["core"]}
                    ]}
                }] | {affinity: .}
            ' <<< "$affinity")
        fi
        ;;
    observability)
        # Node Exporter replaces its default terms when supplied a custom list.
        # Keep its virtual-node exclusions in the same term (logical AND).
        OBSERVABILITY_K3S_EXPORTER_AFFINITY=$(jq -c '
            if .nodeAffinity then
                .nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms[].matchExpressions += [
                    {key: "eks.amazonaws.com/compute-type", operator: "NotIn", values: ["fargate"]},
                    {key: "type", operator: "NotIn", values: ["virtual-kubelet"]}
                ]
            else . end
        ' <<< "$affinity")
        export OBSERVABILITY_K3S_EXPORTER_AFFINITY
        ;;
esac

chart="charts/$service"
template="$chart/values.env.yaml"
variables=$(envsubst --variables "$(cat "$template")")
for name in $variables; do
    if [ "$name" = OPENSEARCH_K3S_STORAGE_CLASS ]; then continue; fi
    value="${!name:?Set $name in $env_file before rendering}"
    if [[ "$name" =~ (_RAM(_MIN|_MAX)?|_TMPFS_SIZE|_SHM_SIZE)$ && "$value" =~ ^([0-9]+([.][0-9]+)?)([kmgtp])[bB]?$ ]]; then
        unit=$(printf '%s' "${BASH_REMATCH[3]}" | tr kmgtp KMGTP)
        export "$name=${BASH_REMATCH[1]}${unit}i"
    fi
done

tmp=$(mktemp -d "$chart/.values.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
envsubst < "$template" > "$tmp/values.yaml"
mv -- "$tmp/values.yaml" "$chart/values.yaml"
