#!/usr/bin/env bash
set -eo pipefail

. ./env/general.env
namespace="${KUBE_NAMESPACE:?Set KUBE_NAMESPACE in env/general.env}"
chart_name=${1:?Set a chart name}
chart="charts/$chart_name"
release="$chart_name"
args=()

case "$chart_name" in
    nifi|nginx)
        release="cogstack-$chart_name"
        ;;
    opensearch|opensearch-dashboards)
        helm repo add opensearch https://opensearch-project.github.io/helm-charts/
        helm dependency build "$chart"
        ;;
    jupyter-hub)
        build_dir=$(mktemp -d "${TMPDIR:-/tmp}/cogstack-jupyter-hub.XXXXXX")
        trap 'rm -rf -- "$build_dir"' EXIT
        cp -R "$chart" "$build_dir/"
        chart="$build_dir/$chart_name"
        chmod -R u+w "$chart"
        . ./env/authentication.env
        JUPYTERHUB_DUMMY_AUTH_PASSWORD="$JUPYTERHUB_DUMMY_AUTH_PASSWORD" \
            jq -n '.jupyterhub.hub.config.DummyAuthenticator.password = env.JUPYTERHUB_DUMMY_AUTH_PASSWORD' \
            > "$build_dir/authentication.json"
        args+=(-f "$build_dir/authentication.json")
        helm repo add jupyterhub https://hub.jupyter.org/helm-chart/
        helm dependency build "$chart"
        ;;
esac

if [ "$chart_name" = opensearch ]; then
    args+=(--set-file "opensearch.config.opensearch\.yml=$chart/config/opensearch.yml")
fi
if [ -n "${HELM_VALUES:-}" ]; then args+=(-f "$HELM_VALUES"); fi
helm upgrade --install "$release" "$chart" -n "$namespace" \
    --wait --timeout "${HELM_TIMEOUT:-10m}" "${args[@]}"
