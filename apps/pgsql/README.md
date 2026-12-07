# PostgreSQL

The Compose app runs the official PostgreSQL 18 image as `samples-db` with a
`db_samples` database and a read-only NiFi login.

## Start the database

Set `POSTGRES_PASSWORD_SAMPLES` and `POSTGRES_INGEST_PASSWORD` in
[`deployment/env/authentication.env`](../../deployment/env/authentication.env)
or export them in your shell. Use distinct bootstrap and ingestion usernames.
Set `POSTGRES_AUTH_FILE` to an absolute path to use a private copy of the auth
file. Database settings and network names are in [`env/`](env/).

Run these commands from the repository root.

```bash
make -C apps/pgsql/docker check-config
make -C apps/pgsql/docker start
```

The default app joins `cogstack-net` and publishes the database at
`127.0.0.1:5554`. `start-dev` joins `nifi-dev-net` and uses its own Compose
volume. `start-prod` joins an existing `cogstack-net` and shares the default
volume. The matching `stop`, `stop-dev` and `stop-prod` targets retain the data.

PostgreSQL creates the logins when it first initializes the volume. For an
existing database, change passwords in PostgreSQL before updating the env file.

## Load sample data

New volumes start empty with `POSTGRES_SAMPLES_INGEST=0`. Set it to `1` and set
`POSTGRES_SAMPLES_DIR` to the absolute path of a CogStack-NiFi checkout's
[`services/pgsamples`](https://github.com/CogStack/CogStack-NiFi/tree/main/services/pgsamples)
directory to run its loader during the first start with a fresh volume.

## Connect NiFi

Export the sample database settings before starting NiFi in the matching
Compose mode. For the default mode, run these commands from the repository root.

```bash
set -a
source "${POSTGRES_AUTH_FILE:-deployment/env/authentication.env}"
source apps/pgsql/env/pgsql.env
set +a
make -C apps/nifi/docker start
```

The database-to-OpenSearch and database-via-OCR templates use
`POSTGRES_SAMPLES_JDBC_URL` and the credential aliases exported by `pgsql.env`.
The default JDBC URL is
`jdbc:postgresql://samples-db:5432/db_samples`.
