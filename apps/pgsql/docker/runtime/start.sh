#!/usr/bin/env bash
set -euo pipefail

if [[ ${1:-} == postgres && -n ${POSTGRES_TLS:-} ]]; then
    # The input is read-only. PostgreSQL requires a private key it can read.
    install -o postgres -g postgres -m 0600 /run/pg-tls-input/server.key /run/pg-tls/server.key
    install -m 0644 /run/pg-tls-input/server.crt /run/pg-tls/server.crt
    set -- "$@" -c ssl=on -c ssl_key_file=/run/pg-tls/server.key \
        -c ssl_cert_file=/run/pg-tls/server.crt -c hba_file=/run/pg-runtime/pg_hba_tls.conf
fi

exec /usr/local/bin/docker-entrypoint.sh "$@"
