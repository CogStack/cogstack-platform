#!/usr/bin/env bash

set -euo pipefail

server_config=/etc/rancher/k3s/config.yaml.d/50-cogstack.yaml
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

install_server_config() {
    local source_config="$script_dir/../../infrastructure/k3s/config.yaml"
    local storage_config="${server_config%/*}/51-cogstack-storage.yaml"
    local storage_setting='disable+: []'

    # SSH setup supplies the result for all servers. A local install checks this host.
    if [[ -z "${K3S_CUSTOM_STORAGE:-}" ]]; then
        K3S_CUSTOM_STORAGE=true
        if ! sudo bash "$script_dir/setup_k3s_storage.sh" --check-mounts; then
            K3S_CUSTOM_STORAGE=false
        fi
        bash "$script_dir/install_k3s.sh"
        bash "$script_dir/install_helm.sh"
        if [[ "$K3S_CUSTOM_STORAGE" = false ]] && sudo -n test -s /etc/rancher/k3s/k3s.yaml; then
            sudo -n systemctl start k3s
            sudo -n bash "$script_dir/setup_k3s_storage.sh" --restore-bundled
        fi
    fi

    if [[ "$K3S_CUSTOM_STORAGE" = true ]]; then
        storage_setting='disable+: [local-storage]'
    fi
    if ! sudo -n cmp -s "$source_config" "$server_config" || ! sudo -n cmp -s - "$storage_config" <<< "$storage_setting"; then
        # Clear the marker only after K3s starts with the new config.
        sudo -n install -D -m 0600 /dev/null "$server_config.pending"
        sudo -n install -m 0600 "$source_config" "$server_config"
        sudo -n tee "$storage_config" > /dev/null <<< "$storage_setting"
    fi
}

if [[ $# -eq 1 && $1 = update-server-config ]]; then
    install_server_config
    if sudo -n test -e "$server_config.pending"; then
        sudo -n systemctl restart k3s
        sudo -n rm -f -- "$server_config.pending"
    else
        sudo -n systemctl start k3s
    fi
    exit 0
fi

case "${1:-}:${2:-}" in
    k3s:server|k3s:agent|kubeconfig:?*) ;;
    *)
        echo "Usage: $0 k3s server|agent [options] | kubeconfig FILE | update-server-config" >&2
        exit 1
        ;;
esac

backend="$1"
role="$2"
shift 2

case "$backend" in
    k3s)
        if [ "$role" = server ]; then
            install_server_config
            set -- --secrets-encryption "$@"
        fi
        k3s --version
        installer="$(mktemp)"
        trap 'rm -f "$installer"' EXIT
        curl -fsSL https://get.k3s.io -o "$installer"
        sudo -n --preserve-env=K3S_TOKEN env INSTALL_K3S_SKIP_DOWNLOAD=true \
            INSTALL_K3S_SKIP_ENABLE=false INSTALL_K3S_SKIP_START=false INSTALL_K3S_FORCE_RESTART=true \
            sh "$installer" "$role" "$@"
        if [ "$role" = "agent" ]; then
            exit 0
        fi
        sudo -n rm -f -- "$server_config.pending"
        kubeconfig="/etc/rancher/k3s/k3s.yaml"
        ;;
    kubeconfig)
        if [ "$#" -ne 0 ]; then
            echo "Usage: $0 kubeconfig FILE" >&2
            exit 1
        fi
        kubeconfig="$role"
        ;;
esac

if ! sudo -n test -r "$kubeconfig"; then
    echo "Kubeconfig unavailable: $kubeconfig. Initialize or start the control plane first." >&2
    exit 1
fi

config_dir="${HOME}/.kube"
config_file="${config_dir}/config"
if [ -e "$config_file" ] || [ -L "$config_file" ]; then
    echo "Existing kubeconfig retained: $config_file"
    echo "Use: sudo kubectl --kubeconfig \"$kubeconfig\" get nodes"
else
    mkdir -p "$config_dir"
    sudo -n install -m 0600 -o "$(id -u)" -g "$(id -g)" "$kubeconfig" "$config_file"
    echo "Kubeconfig installed: $config_file"
    echo "Use: kubectl --kubeconfig \"$config_file\" get nodes"
fi
