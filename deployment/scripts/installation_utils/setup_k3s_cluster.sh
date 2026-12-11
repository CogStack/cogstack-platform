#!/usr/bin/env bash

set -euo pipefail

if [ "$#" -eq 0 ]; then
    echo "Usage: $0 [user@]FIRST_SERVER [[user@]SERVER ...]" >&2
    exit 1
fi

deployment_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
utils=scripts/installation_utils
nodes=("$@")
remote_dirs=()
server_tokens=()
custom_storage=true

remote() {
    ssh -o BatchMode=no -S none -- "$@"
}

cleanup() {
    for index in "${!remote_dirs[@]}"; do
        remote "${nodes[index]}" "rm -rf -- ${remote_dirs[index]}" || true
    done
}
trap cleanup EXIT

server_token() {
    remote "$1" 'sudo -n bash -s' <<'REMOTE'
set -euo pipefail
if [ -s /var/lib/rancher/k3s/server/token ]; then
    cat /var/lib/rancher/k3s/server/token
elif [ -e /var/lib/rancher/k3s/server ] || [ -e /var/lib/rancher/k3s/agent ]; then
    echo "Existing K3s state has no server token; stopping." >&2
    exit 1
fi
REMOTE
}

for node in "${nodes[@]}"; do
    echo "Installing prerequisites on $node..."
    if ! remote "$node" 'sudo -n true'; then
        echo "$node requires passwordless sudo for remote setup." >&2
        exit 1
    fi
    remote_dir="$(remote "$node" 'mktemp -d')"
    printf -v remote_dir '%q' "$remote_dir"
    remote_dirs+=("$remote_dir")
    tar -C "$deployment_dir" -cf - "$utils" infrastructure/k3s/config.yaml infrastructure/k3s/storage.yaml | \
        remote "$node" "tar -xf - -C $remote_dir"
    remote "$node" "sudo -n env INSTALL_K3S=false bash $remote_dir/$utils/install_os_tools_and_software.sh"
    if ! remote "$node" "sudo -n bash $remote_dir/$utils/setup_k3s_storage.sh --check-mounts"; then
        echo "Warning: storage check failed on $node. Keeping bundled K3s local-storage for the cluster." >&2
        custom_storage=false
    fi
    existing_token="$(server_token "$node")"
    server_tokens+=("$existing_token")
    if [[ -n "$existing_token" && "$existing_token" != "${server_tokens[0]}" ]]; then
        echo "$node belongs to another cluster; stopping." >&2
        exit 1
    fi
done

# Finish every mount check before installing K3s on the first server.
for index in "${!nodes[@]}"; do
    remote "${nodes[index]}" "sudo -n bash ${remote_dirs[index]}/$utils/install_k3s.sh &&
        sudo -n bash ${remote_dirs[index]}/$utils/install_helm.sh"
done

config_env="K3S_CUSTOM_STORAGE=$custom_storage"
token="${server_tokens[0]}"
if [ -z "$token" ]; then
    remote "${nodes[0]}" "$config_env bash ${remote_dirs[0]}/$utils/setup_kubernetes_cluster.sh k3s server --cluster-init"
    token="$(server_token "${nodes[0]}")"
fi
if [ -z "$token" ]; then
    echo "K3s server token is unavailable." >&2
    exit 1
fi
if [ "${#nodes[@]}" -gt 1 ]; then
    remote "${nodes[0]}" 'sudo -n test -d /var/lib/rancher/k3s/server/db/etcd' || {
        echo "The first server must use embedded etcd before other servers can join." >&2
        exit 1
    }
fi

if [[ -n "${server_tokens[0]}" ]]; then
    if [[ "$custom_storage" = false ]]; then
        remote "${nodes[0]}" "sudo -n systemctl start k3s &&
            sudo -n bash ${remote_dirs[0]}/$utils/setup_k3s_storage.sh --restore-bundled"
    fi
    remote "${nodes[0]}" "$config_env bash ${remote_dirs[0]}/$utils/setup_kubernetes_cluster.sh update-server-config"
fi

server_host="${nodes[0]#*@}"
if [[ "$server_host" == *:* && "$server_host" != \[*\] ]]; then
    server_host="[$server_host]"
fi
printf -v server_url '%q' "https://${server_host}:6443"
for ((index = 1; index < ${#nodes[@]}; index++)); do
    node="${nodes[index]}"
    if [ -n "${server_tokens[index]}" ]; then
        remote "$node" "$config_env bash ${remote_dirs[index]}/$utils/setup_kubernetes_cluster.sh update-server-config"
    else
        printf '%s\n' "$token" | remote "$node" \
            "IFS= read -r K3S_TOKEN && export K3S_TOKEN && $config_env bash ${remote_dirs[index]}/$utils/setup_kubernetes_cluster.sh k3s server --server $server_url"
    fi
done

if [[ "$custom_storage" = true ]]; then
    remote "${nodes[0]}" "sudo -n bash ${remote_dirs[0]}/$utils/setup_k3s_storage.sh"
fi

for index in "${!nodes[@]}"; do
    echo "Verifying ${nodes[index]}..."
    remote "${nodes[index]}" \
        "sudo -n install -m 0600 -o \"\$(id -u)\" -g \"\$(id -g)\" /etc/rancher/k3s/k3s.yaml ${remote_dirs[index]}/kubeconfig &&
        bash ${remote_dirs[index]}/$utils/verify_docker.sh &&
        KUBECONFIG=${remote_dirs[index]}/kubeconfig bash ${remote_dirs[index]}/$utils/verify_k3s.sh"
done
