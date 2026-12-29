#!/usr/bin/env bash
set -euo pipefail

case "$1" in
    docker)
        env_dir="$(dirname -- "${BASH_SOURCE[0]}")/../../env"
        # shellcheck source=../../env/authentication.env
        source "${COGSTACK_AUTH_ENV_FILE:-$env_dir/authentication.env}"
        # shellcheck source=../../env/medcat-trainer.env
        source "$env_dir/medcat-trainer.env"
        pg_exec=(docker exec -i "${POSTGRES_CONTAINER_NAME:-$MEDCAT_TRAINER_DB_HOST}")
        ;;
    k3s)
        config=$(jq -ec '.data')
        MEDCAT_TRAINER_DB_HOST=$(jq -er '.DB_HOST' <<< "$config")
        MEDCAT_TRAINER_DB_PORT=$(jq -er '.DB_PORT' <<< "$config")
        MEDCAT_TRAINER_DB_NAME=$(jq -er '.DB_NAME' <<< "$config")
        pg_exec=(kubectl -n "${2:?Set the namespace}" exec -i "$MEDCAT_TRAINER_DB_HOST-0" --)
        ;;
    *) echo "Expected docker or k3s" >&2; exit 1 ;;
esac

# Only administer the platform instance. An external database has its own administrator.
if [[ $MEDCAT_TRAINER_DB_HOST != cogstack-databank-pgsql || $MEDCAT_TRAINER_DB_PORT != 5432 ]]; then
    exit 0
fi

# Send credentials on stdin. Use the local postgres socket only for setup.
{
    printf 'export PGUSER=%q PGDATABASE=%q PGPASSWORD=%q\n' \
        "${MEDCAT_TRAINER_DB_USER:?}" "${MEDCAT_TRAINER_DB_NAME:?}" "${MEDCAT_TRAINER_DB_PASSWORD:?}"
    cat <<'SCRIPT'
if [[ $PGUSER == postgres || $PGUSER == "$POSTGRES_INGEST_USER" ||
      $PGDATABASE == "$POSTGRES_DB" || $PGDATABASE == "$POSTGRES_SAMPLES_DB_NAME" ]]; then
    echo "Trainer requires a separate PostgreSQL database and login." >&2
    exit 1
fi

psql -Xqw -U postgres -d postgres -v ON_ERROR_STOP=1 <<'SQL'
\getenv trainer_user PGUSER
\getenv trainer_db PGDATABASE
\getenv trainer_password PGPASSWORD

SELECT EXISTS (SELECT FROM pg_roles WHERE rolname = :'trainer_user')
    OR EXISTS (SELECT FROM pg_database WHERE datname = :'trainer_db') AS in_use,
    EXISTS (
        SELECT FROM pg_database d JOIN pg_roles r ON r.oid = d.datdba
        WHERE d.datname = :'trainer_db' AND r.rolname = :'trainer_user'
          AND r.rolcanlogin AND NOT (r.rolsuper OR r.rolcreatedb OR r.rolcreaterole)
    ) AS trainer_owns_db
\gset

\if :trainer_owns_db
    -- Keep existing data and credentials. Check the login below.
\elif :in_use
    DO $$ BEGIN RAISE EXCEPTION 'Trainer database or role is already in use'; END $$;
\else
    CREATE ROLE :"trainer_user" LOGIN PASSWORD :'trainer_password';
    CREATE DATABASE :"trainer_db" OWNER :"trainer_user";
    REVOKE ALL ON DATABASE :"trainer_db" FROM PUBLIC;
\endif
SQL

psql -Xqw -h 127.0.0.1 -c 'SELECT 1' >/dev/null
SCRIPT
} | "${pg_exec[@]}" bash -seu
