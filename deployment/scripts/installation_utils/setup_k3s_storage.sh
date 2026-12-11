#!/usr/bin/env bash

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source_values="$script_dir/../../infrastructure/k3s/storage.yaml"
applied_values=/etc/rancher/k3s/storage.yaml
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

select_mounted_paths() {
    local candidate_paths path
    local mounted_paths=()

    candidate_paths="$(yq -r '.candidatePaths | unique | .[]' "$source_values")" || return 1
    while IFS= read -r path; do
        [[ -n "$path" ]] || continue
        if mountpoint -q -- "$path"; then
            mounted_paths+=("$path")
        else
            echo "Skipping unmounted storage path $path on $(hostname)." >&2
        fi
    done <<< "$candidate_paths"

    if [[ ${#mounted_paths[@]} -eq 0 ]]; then
        mounted_paths=(/var/lib/rancher/k3s/storage)
    fi
    yq -y -n --arg paths "$(printf '%s\n' "${mounted_paths[@]}")" '$paths | split("\n")'
}

create_node_entry() {
    local node_name

    # Use K3s's registered name, which may differ from the hostname.
    node_name="$(openssl x509 -in /var/lib/rancher/k3s/agent/client-kubelet.crt \
        -noout -subject -nameopt RFC2253 | sed -n 's/.*CN=system:node:\([^,]*\).*/\1/p')"
    if [[ -z "$node_name" ]]; then
        echo "Cannot read this server's K3s node name. Start K3s before configuring storage." >&2
        return 1
    fi
    kubectl wait --for=create "node/$node_name" --timeout=2m > /dev/null || return 1

    # Read the selected paths from stdin and attach this node's name.
    yq -y --arg node "$node_name" '{node: $node, paths: .}'
}

case "${1:-}" in
    --select-paths)
        select_mounted_paths
        exit
        ;;
    --node-map)
        create_node_entry
        exit
        ;;
    --nodes-from-stdin)
        new_entries="$(cat)"
        ;;
    "")
        new_entries="$(select_mounted_paths | create_node_entry)"
        ;;
    *)
        echo "Usage: $0 [--select-paths | --node-map | --nodes-from-stdin]" >&2
        exit 1
        ;;
esac

# Remote setup configures every server before reaching this step.
# A local run configures this server and requires remote setup for a new multi-node cluster.
installed_release="$(helm list -n local-path-storage --filter '^local-path-provisioner$' --short)"
if [[ "${1:-}" != --nodes-from-stdin ]]; then
    node_count="$(kubectl get nodes -o name | wc -l)"
    if [[ -z "$installed_release" && "$node_count" -ne 1 ]]; then
        echo "For the first storage install, run make setup-k3s-cluster-remote with all servers to disable bundled storage on every server." >&2
        exit 1
    fi
    bash "$script_dir/setup_kubernetes_cluster.sh" update-server-config
fi

# Load the other nodes' entries so a local retry preserves their paths.
existing_entries=""
if [[ -n "$installed_release" ]]; then
    existing_entries="$(helm get values local-path-provisioner -n local-path-storage -o yaml |
        yq -y '.nodePathMap[]?')"
fi

default_entry='
node: DEFAULT_PATH_FOR_NON_LISTED_NODES
paths:
  - /var/lib/rancher/k3s/storage
'

# Entries later in the input replace earlier entries for the same node.
node_path_map="$(printf '%s\n---\n%s\n---\n%s\n' "$existing_entries" "$default_entry" "$new_entries" |
    yq -y -s '
        map(select(.node != null))
        | group_by(.node)
        | map(last)
        | {nodePathMap: .}
    ')"

# Combine the chart settings and node paths, then save the complete Helm values.
mkdir -p /etc/rancher/k3s
printf '%s\n---\n%s\n' "$(cat "$source_values")" "$node_path_map" |
    yq -y -s '.[0] * .[-1] | del(.candidatePaths)' > "$applied_values.pending"
mv -- "$applied_values.pending" "$applied_values"

# Wait for K3s to release the bundled StorageClass before Helm takes over.
kubectl wait --for=delete storageclass --field-selector metadata.name=local-path \
    --selector objectset.rio.cattle.io/hash --timeout=2m
helm upgrade --install local-path-provisioner \
    oci://ghcr.io/rancher/local-path-provisioner/charts/local-path-provisioner \
    --version 0.0.38 --namespace local-path-storage --create-namespace \
    --values "$applied_values" --wait
