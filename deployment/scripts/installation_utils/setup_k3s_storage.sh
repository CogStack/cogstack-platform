#!/usr/bin/env bash

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
values="$script_dir/../../infrastructure/k3s/storage.yaml"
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

# A standalone make setup-k3s-storage uses the decision made at cluster setup.
if ! grep -Fqx 'disable+: [local-storage]' /etc/rancher/k3s/config.yaml.d/51-cogstack-storage.yaml; then
    exit 0
fi
kubectl wait --for=delete storageclass --field-selector metadata.name=local-path \
    --selector objectset.rio.cattle.io/hash --timeout=2m
helm upgrade --install local-path-provisioner \
    oci://ghcr.io/rancher/local-path-provisioner/charts/local-path-provisioner \
    --version 0.0.38 --namespace local-path-storage --create-namespace \
    --values "$values" --wait
