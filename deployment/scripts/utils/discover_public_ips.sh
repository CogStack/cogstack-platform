#!/usr/bin/env bash
# Source after certificate or NiFi settings to append the public IPs to both.
# shellcheck source=../../env/general.env
source "${BASH_SOURCE[0]%/*}/../../env/general.env"

public_ips=${COGSTACK_PUBLIC_IP:-}
if [[ -z "$public_ips" ]]; then
    public_ips=$(kubectl --request-timeout=3s get services -A \
        -l app.kubernetes.io/name=traefik -o json 2>/dev/null |
        jq -r '.items[].status.loadBalancer.ingress[]?.ip // empty' 2>/dev/null) || public_ips=
    if [[ -z "$public_ips" ]]; then
        public_ips=$(kubectl --request-timeout=3s get nodes -o json 2>/dev/null |
            jq -r '.items[].status.addresses[]? | select(.type == "InternalIP" or .type == "ExternalIP") | .address' 2>/dev/null) || public_ips=
    fi
fi

for public_ip in $public_ips; do
    NGINX_TLS_SANS="${NGINX_TLS_SANS:+$NGINX_TLS_SANS,}IP:$public_ip"
    if [[ "$public_ip" == *:* ]]; then public_ip="[$public_ip]"; fi
    NIFI_WEB_PROXY_HOST="${NIFI_WEB_PROXY_HOST:+$NIFI_WEB_PROXY_HOST,}$public_ip,$public_ip:443"
done
export NGINX_TLS_SANS NIFI_WEB_PROXY_HOST

if [[ -z "$public_ips" ]]; then
    echo "No public IPs detected; set COGSTACK_PUBLIC_IP for direct-IP HTTPS." >&2
fi
