#!/usr/bin/env bash
set -e

case "$POSTGRES_SAMPLES_INGEST" in
    0) ;;
    1)
        if [[ ! -r /pgsamples/init_db.sh ]]; then
            echo 'Set POSTGRES_SAMPLES_DIR to the CogStack-NiFi services/pgsamples directory.' >&2
            exit 1
        fi
        COGSTACK_INGEST_USER="$POSTGRES_INGEST_USER" \
            COGSTACK_INGEST_PASSWORD="$POSTGRES_INGEST_PASSWORD" bash /pgsamples/init_db.sh
        touch "$PGDATA/.samples-loaded"
        ;;
    *) echo 'POSTGRES_SAMPLES_INGEST must be 0 or 1.' >&2; exit 1 ;;
esac
