#!/usr/bin/env bash
set -eo pipefail

. ./env/general.env
namespace="${KUBE_NAMESPACE:?}"
auth_env_file=${COGSTACK_AUTH_ENV_FILE:-./env/authentication.env}
chart_name=${1:?Set a chart name}
chart="charts/$chart_name"
release="$chart_name"
args=()
wait_args=(--wait)

case "$chart_name" in
    nifi|nginx)
        release="cogstack-$chart_name"
        ;;
    opensearch|opensearch-dashboards)
        helm repo add opensearch https://opensearch-project.github.io/helm-charts/
        helm dependency build "$chart"
        ;;
    observability)
        helm dependency build "$chart"
        ;;
    openbao)
        helm repo add openbao https://openbao.github.io/openbao-helm
        helm dependency build "$chart"
        # An operator must initialize and unseal the server before it becomes Ready.
        wait_args=()
        ;;
    medcat-trainer)
        # shellcheck source=../../env/authentication.env
        . "$auth_env_file"
        secret=medcat-trainer-auth
        admin_keys=(MCTRAINER_BOOTSTRAP_ADMIN_{USERNAME,EMAIL,PASSWORD})
        if [ -z "${MCTRAINER_BOOTSTRAP_ADMIN_PASSWORD:-}" ]; then
            trainer_auth=$(kubectl -n "$namespace" get secret "$secret" -o json)
            MEDCAT_TRAINER_DB_USER=$(jq -r '.data.MEDCAT_TRAINER_DB_USER // "" | @base64d' <<< "$trainer_auth")
            MEDCAT_TRAINER_DB_PASSWORD=$(jq -r '.data.MEDCAT_TRAINER_DB_PASSWORD // "" | @base64d' <<< "$trainer_auth")
        elif [ "$MCTRAINER_BOOTSTRAP_ADMIN_PASSWORD" = admin ]; then
            printf '%s\n' 'Choose a Trainer bootstrap password other than the factory default.' >&2
            exit 1
        fi
        : "${MEDCAT_TRAINER_DB_USER:?}" "${MEDCAT_TRAINER_DB_PASSWORD:?}"
        export MEDCAT_TRAINER_DB_USER MEDCAT_TRAINER_DB_PASSWORD
        # Provision against the same values as the release, including stdin overrides.
        if [[ ${HELM_VALUES:-} == - ]]; then
            HELM_VALUES=$(mktemp)
            trap 'rm -f -- "$HELM_VALUES"' EXIT
            cat > "$HELM_VALUES"
        fi
        helm template "$release" "$chart" -n "$namespace" ${HELM_VALUES:+-f "$HELM_VALUES"} \
            --show-only templates/medcat-trainer-env-configmap.yaml |
            kubectl create --dry-run=client -f - -o json |
            bash scripts/security/provision_medcat_trainer_db.sh k3s "$namespace"
        if [ -n "${MCTRAINER_BOOTSTRAP_ADMIN_PASSWORD:-}" ]; then
            export "${admin_keys[@]}"
            jq -n --arg name "$secret" '{
                apiVersion: "v1", kind: "Secret", type: "Opaque", metadata: {name: $name},
                data: (env | {
                    MEDCAT_TRAINER_DB_USER,
                    MEDCAT_TRAINER_DB_PASSWORD,
                    MCTRAINER_BOOTSTRAP_ADMIN_USERNAME,
                    MCTRAINER_BOOTSTRAP_ADMIN_EMAIL,
                    MCTRAINER_BOOTSTRAP_ADMIN_PASSWORD
                } | map_values(@base64))
            }' | kubectl -n "$namespace" apply --server-side --field-manager=cogstack-auth -f -
        fi
        for key in "${admin_keys[@]}"; do
            args+=(--set-string "envValueFrom.$key.secretKeyRef.name=$secret")
            args+=(--set-string "envValueFrom.$key.secretKeyRef.key=$key")
        done
        ;;
    jupyter-hub)
        build_dir=$(mktemp -d "${TMPDIR:-/tmp}/cogstack-jupyter-hub.XXXXXX")
        trap 'rm -rf -- "$build_dir"' EXIT
        cp -R "$chart" "$build_dir/"
        chart="$build_dir/$chart_name"
        chmod -R u+w "$chart"
        . ./env/jupyter-hub.env
        args+=(--set-string "jupyterhub.hub.extraFiles.cogstack.mountPath=/usr/local/etc/jupyterhub/jupyterhub_config.d/jupyterhub_config.py")
        args+=(--set-file "jupyterhub.hub.extraFiles.cogstack.stringData=../apps/jupyter-hub/config/jupyterhub_config.py")
        if [[ "$JUPYTERHUB_ENABLE_OIDC_AUTH" == true ]]; then
            (
                # shellcheck source=../../env/authentication.env
                . "$auth_env_file"
                JUPYTERHUB_OAUTH_CLIENT_ID="${JUPYTERHUB_OAUTH_CLIENT_ID:?}" \
                JUPYTERHUB_OAUTH_CLIENT_SECRET="${JUPYTERHUB_OAUTH_CLIENT_SECRET:?}" \
                jq -n '.jupyterhub.hub.config = {
                    JupyterHub: {authenticator_class: "oauthenticator.generic.GenericOAuthenticator"},
                    Authenticator: {auto_login: true, allowed_users: [], admin_users: []},
                    GenericOAuthenticator: {
                        client_id: env.JUPYTERHUB_OAUTH_CLIENT_ID,
                        client_secret: env.JUPYTERHUB_OAUTH_CLIENT_SECRET
                    }
                }'
            ) > "$build_dir/authentication.json"
            args+=(-f "$build_dir/authentication.json")
        elif [[ "$JUPYTERHUB_ENABLE_OIDC_AUTH" != false ]]; then
            echo "JUPYTERHUB_ENABLE_OIDC_AUTH must be true or false" >&2
            exit 1
        fi
        helm repo add jupyterhub https://hub.jupyter.org/helm-chart/
        helm dependency build "$chart"
        ;;
esac

if [ "$chart_name" = nifi ]; then
    # shellcheck source=../../env/nifi.env
    . "${COGSTACK_NIFI_ENV_FILE:-./env/nifi.env}"
    . scripts/utils/discover_public_ips.sh
    if [ -n "$public_ips" ]; then
        proxy_values=$(mktemp)
        trap 'rm -f -- "$proxy_values"' EXIT
        jq -n '{nifi: {web_proxy_host: env.NIFI_WEB_PROXY_HOST}}' > "$proxy_values"
        args+=(-f "$proxy_values")
    fi
elif [ "$chart_name" = opensearch ]; then
    . ./env/opensearch.env
    args+=(--set-file "opensearch.config.opensearch\.yml=$chart/config/opensearch.yml")
    # The chart's config checksum excludes the external opensearch-env ConfigMap.
    args+=(--set-string "opensearch.podAnnotations.cogstack\.org/opensearch-log-level=$OPENSEARCH_LOG_LEVEL")
fi
if [ -n "${HELM_VALUES:-}" ]; then args+=(-f "$HELM_VALUES"); fi
helm upgrade --install "$release" "$chart" -n "$namespace" \
    "${wait_args[@]}" --timeout "${HELM_TIMEOUT:-10m}" "${args[@]}"
