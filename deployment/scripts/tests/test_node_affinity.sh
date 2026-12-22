#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
mkdir charts
ln -s "$root/env" env

render() {
    env "${prefix}_K3S_WHITELIST=$1" "${prefix}_K3S_BLACKLIST=$2" OPENSEARCH_K3S_REPLICA_COUNT=1 \
        bash "$root/scripts/utils/render_helm_values.sh" "$service"
}

check() {
    render "$1" "$2"
    helm template "$service" "charts/$service" | yq -es --arg op "$3" '
        first(.[] | select(.kind == "Deployment" or .kind == "StatefulSet"))
        | .spec.template.spec.affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms
        | if $op == "" then length == 0 else
            . == [{matchExpressions: [{key: "kubernetes.io/hostname", operator: $op, values: ["worker-1", "worker-2"]}]}]
          end' >/dev/null
}

if [[ $# == 0 ]]; then
    set -- nifi pgsql opensearch opensearch-dashboards jupyter-hub medcat-trainer medcat-service ocr-service observability openbao
fi
for service in "$@"; do
    echo "Checking $service node affinity"
    cp -RL "$root/charts/$service" charts/
    prefix=$(printf %s "$service" | tr '[:lower:]-' '[:upper:]_')
    check "worker-1, worker-2" "" In
    if [[ $service == nifi ]]; then
        check "" "worker-1, worker-2" NotIn
        check "" "" ""
        render worker-1 worker-2 2>error && exit 1
        grep -q "Set only one" error
    fi
done
