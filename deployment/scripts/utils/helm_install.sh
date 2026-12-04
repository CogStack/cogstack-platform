#!/usr/bin/env bash
set -eo pipefail

. ./env/general.env
namespace="${KUBE_NAMESPACE:?Set KUBE_NAMESPACE in env/general.env}"
chart="charts/${CHART:?Set CHART to a directory under deployment/charts}"
release="$CHART"
args=()

case "$CHART" in
    nifi|nginx)
        release="cogstack-$CHART"
        ;;
    opensearch|opensearch-dashboards)
        helm repo add opensearch https://opensearch-project.github.io/helm-charts/
        helm dependency build "$chart"
        ;;
    jupyter-hub)
        build_dir=$(mktemp -d "${TMPDIR:-/tmp}/cogstack-jupyter-hub.XXXXXX")
        trap 'rm -rf -- "$build_dir"' EXIT
        cp -R "$chart" "$build_dir/"
        chart="$build_dir/$CHART"
        chmod -R u+w "$chart"
        helm repo add jupyterhub https://hub.jupyter.org/helm-chart/
        helm dependency build "$chart"
        ;;
esac

if [ "$CHART" = opensearch ]; then
    args+=(--set-file "opensearch.config.opensearch\.yml=$chart/config/opensearch.yml")
fi
if [ -n "${HELM_VALUES:-}" ]; then args+=(-f "$HELM_VALUES"); fi
helm upgrade --install "$release" "$chart" -n "$namespace" \
    --wait --timeout "${HELM_TIMEOUT:-10m}" "${args[@]}"
