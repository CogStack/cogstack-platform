#!/usr/bin/env bash
set -euo pipefail

# Use the platform namespace unless the test created its own.
namespace=${1:-}
if [[ -z "$namespace" ]]; then
    source deployment/env/general.env
    namespace=$KUBE_NAMESPACE
fi

kube=(kubectl --namespace "$namespace" --request-timeout=10s)

# Keep collecting diagnostics even if a resource or container is unavailable.
"${kube[@]}" get deploy,statefulset,pods,svc,pvc || true
"${kube[@]}" get events --sort-by=.metadata.creationTimestamp || true
while IFS= read -r pod; do
    "${kube[@]}" logs "$pod" --all-containers --prefix --tail=100 || true
done < <("${kube[@]}" get pods -o name)
