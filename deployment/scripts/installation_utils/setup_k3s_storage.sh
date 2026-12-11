#!/usr/bin/env bash

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
values="$script_dir/../../infrastructure/k3s/storage.yaml"
storage_config=/etc/rancher/k3s/config.yaml.d/51-cogstack-storage.yaml
pending="$storage_config.pending"
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

case "${1:-}" in
    --check-mounts)
        paths="$(yq -er '.nodePathMap[].paths[]' "$values")" || {
            echo "Warning: cannot read storage mount points on $(hostname). Using bundled K3s local-storage." >&2
            exit 1
        }
        while IFS= read -r path; do
            if ! mountpoint -q -- "$path"; then
                echo "Warning: $path is not a mount point on $(hostname). Using bundled K3s local-storage." >&2
                exit 1
            fi
        done <<< "$paths"
        exit 0
        ;;
    --restore-bundled)
        # Release the StorageClass before K3s starts managing it again.
        helm uninstall local-path-provisioner -n local-path-storage --ignore-not-found --wait
        exit 0
        ;;
    "") ;;
    *) echo "Usage: $0 [--check-mounts | --restore-bundled]" >&2; exit 1 ;;
esac

# A standalone run can retry after mounts are fixed or remote setup stopped early.
if [[ ! -f "$storage_config" ]] || grep -Fqx 'disable+: []' "$storage_config"; then
    if ! bash "$script_dir/setup_k3s_storage.sh" --check-mounts; then
        if [[ ! -f "$storage_config" ]]; then
            install -D -m 0600 /dev/null "$storage_config"
            printf 'disable+: []\n' > "$storage_config"
        fi
        echo "Keeping bundled K3s local-storage."
        exit 0
    fi
    install -D -m 0600 /dev/null "$pending"
    printf 'disable+: [local-storage]\n' > "$storage_config"
fi

if ! grep -Fqx 'disable+: [local-storage]' "$storage_config"; then
    exit 0
fi

if [[ -e "$pending" ]]; then
    if systemctl is-active --quiet k3s; then
        systemctl restart k3s
    else
        systemctl start k3s
    fi
    rm -f -- "$pending"
fi

kubectl wait --for=delete storageclass --field-selector metadata.name=local-path \
    --selector objectset.rio.cattle.io/hash --timeout=2m

helm upgrade --install local-path-provisioner \
    oci://ghcr.io/rancher/local-path-provisioner/charts/local-path-provisioner \
    --version 0.0.38 --namespace local-path-storage --create-namespace \
    --values "$values" --wait
