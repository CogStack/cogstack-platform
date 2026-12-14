#!/usr/bin/env bash
set -eo pipefail

# Make orders the certificate prerequisites in make/certs.mk.
CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.."

action=${1:?Set a certificate action}
case "$action" in
    k3s|all|load)
        # shellcheck source=../../env/general.env
        source env/general.env
        export CLUSTER_DOMAIN KUBE_NAMESPACE="${KUBE_NAMESPACE:?Set KUBE_NAMESPACE in env/general.env}"
        ;;
esac
if [[ "$action" != nifi && -f env/certificates.env ]]; then
    set -a
    # shellcheck source=../../env/certificates.env
    source env/certificates.env
    set +a
fi
certs_dir="${SECURITY_DIR:-security}/certificates"

case "$action" in
    nginx|k3s) source scripts/utils/discover_public_ips.sh ;;
esac

create_shared_opensearch() {
    local service=opensearch-cluster-master
    local service_dns="$service.${KUBE_NAMESPACE:-search}.svc"

    OPENSEARCH_NODE_DNS_NAMES="${OPENSEARCH_NODE_DNS_NAMES:-localhost,$service,$service_dns,$service_dns.${CLUSTER_DOMAIN:-cluster.local}}" \
        bash scripts/security/create_opensearch_node_cert.sh opensearch-shared
}

case "$action" in
    root) bash scripts/security/create_root_ca_cert.sh ;;
    nifi) bash scripts/security/create_nifi_certs.sh ;;
    nginx) bash scripts/security/create_nginx_certs.sh ;;
    pgsql) bash scripts/security/create_pgsql_cert.sh ;;
    opensearch) bash scripts/security/create_opensearch_client_admin_certs.sh --admin-only ;;
    opensearch-shared) create_shared_opensearch ;;
    opensearch-nodes)
        read -r -a nodes <<< "${NODES:-}"
        bash scripts/security/create_opensearch_node_cert.sh "${nodes[@]}"
        ;;
    k3s)
        bash scripts/security/create_nginx_certs.sh
        create_shared_opensearch
        ;;
    all)
        bash scripts/security/create_nifi_certs.sh
        OPENSEARCH_DASHBOARDS_DNS_NAMES="${OPENSEARCH_DASHBOARDS_DNS_NAMES:-localhost}" \
            bash scripts/security/create_opensearch_client_admin_certs.sh
        ;;
    load)
        service=${2:-}
        case "$service" in
            all) services=(nginx opensearch) ;;
            nginx|opensearch) services=("$service") ;;
            *) printf 'Usage: make k3s-load-certs <nginx|opensearch|all>\n' >&2; exit 2 ;;
        esac
        manifests=()
        for service in "${services[@]}"; do
            case "$service" in
                nginx) secret=(tls nginx-tls --cert="$certs_dir/nginx/tls.crt" --key="$certs_dir/nginx/tls.key") ;;
                opensearch) secret=(generic opensearch-node-tls
                    --from-file="node.crt=$certs_dir/opensearch/opensearch-shared.crt"
                    --from-file="node.key=$certs_dir/opensearch/opensearch-shared.key"
                    --from-file="ca.crt=$certs_dir/opensearch/elastic-stack-ca.crt.pem") ;;
            esac
            manifest=$(kubectl -n "$KUBE_NAMESPACE" create secret "${secret[@]}" --dry-run=client -o yaml)
            manifests+=("$manifest")
        done
        printf -- '---\n%s\n' "${manifests[@]}" |
            kubectl -n "$KUBE_NAMESPACE" apply --server-side --field-manager=cogstack-certificates -f -
        ;;
    delete)
        selection=${2:-}
        case "$selection" in
            all) targets=("$certs_dir"/{root,nifi,opensearch,nginx}) ;;
            nifi|opensearch|nginx) targets=("$certs_dir/$selection") ;;
            *) printf 'Usage: make delete-cert <all|nifi|opensearch|nginx>\n' >&2; exit 2 ;;
        esac
        if [[ -L "$certs_dir" ]]; then
            printf 'Certificate directory is a symlink: %s\n' "$certs_dir" >&2
            exit 1
        fi
        if [[ ! -t 0 ]]; then
            printf 'Certificate deletion requires an interactive terminal.\n' >&2
            exit 1
        fi
        read -r -p "Delete $selection certificate bundles in $certs_dir? [y/N] " answer
        if [[ "$answer" == [yY] || "$answer" == [yY][eE][sS] ]]; then
            rm -rf -- "${targets[@]}"
        fi
        ;;
    *) printf 'Unknown certificate action %s.\n' "$action" >&2; exit 2 ;;
esac
