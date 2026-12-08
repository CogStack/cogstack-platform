#!/usr/bin/env bash
set -e

case "${POSTGRES_SAMPLES_INGEST:-0}" in
    0) ;;
    1)
        if [[ ! -r /pgsamples/init_db.sh ]]; then
            echo 'Mount the apps/pgsql/pgsamples directory at /pgsamples.' >&2
            exit 1
        fi
        bash /pgsamples/init_db.sh
        touch "$PGDATA/.samples-loaded"
        ;;
    *) echo 'POSTGRES_SAMPLES_INGEST must be 0 or 1.' >&2; exit 1 ;;
esac
