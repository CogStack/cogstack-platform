#!/usr/bin/env bash
set -euo pipefail
umask 077

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
security_dir=$(cd -- "${SECURITY_DIR:-$script_dir/../../security}" && pwd)
profile="$script_dir/../../security/templates/ssl-extensions-x509.cnf"
ca_dir="$security_dir/certificates/root"
tls_dir=${POSTGRES_TLS_DIR:-"$security_dir/certificates/postgresql"}
hostname=cogstack-databank-pgsql

if [[ ! -r "$ca_dir/root-ca.pem" || ! -r "$ca_dir/root-ca.key" ]]; then
    printf 'Existing CogStack CA files must be readable in %s.\n' "$ca_dir" >&2
    exit 1
fi

# Reserve a new directory so issuance cannot overwrite an existing key pair.
mkdir -p -- "$(dirname -- "$tls_dir")"
mkdir -- "$tls_dir"
trap 'rm -f -- "$tls_dir/server.key" "$tls_dir/server.crt"; rmdir -- "$tls_dir"' EXIT

serial=$(openssl rand -hex 16)
openssl req -new -newkey rsa:2048 -nodes -sha256 -subj "/CN=$hostname" \
    -keyout "$tls_dir/server.key" |
    openssl x509 -req -sha256 -days 365 -set_serial "0x$serial" \
        -CA "$ca_dir/root-ca.pem" -CAkey "$ca_dir/root-ca.key" \
        -extfile "$profile" -extensions v3_pgsql -out "$tls_dir/server.crt"
openssl verify -purpose sslserver -verify_hostname "$hostname" \
    -CAfile "$ca_dir/root-ca.pem" "$tls_dir/server.crt"
chmod 0644 "$tls_dir/server.crt"
trap - EXIT
printf 'PostgreSQL certificate and key written to %s\n' "$tls_dir"
