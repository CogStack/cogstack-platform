#!/usr/bin/env bash

set -e

config_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../config" && pwd)"
secret_file="$config_dir/jupyterhub_cookie_secret"

if [[ -d "$secret_file" ]]; then
    printf 'Cookie secret path is a directory: %s\n' "$secret_file" >&2
    exit 1
fi

umask 077
temp_file="$(mktemp "$secret_file.XXXXXX")"
trap 'rm -f "$temp_file"' EXIT
openssl rand -hex 32 > "$temp_file"
chmod 600 "$temp_file"
mv -f "$temp_file" "$secret_file"
