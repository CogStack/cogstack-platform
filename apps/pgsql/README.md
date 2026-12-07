# PostgreSQL

The Compose app runs the official PostgreSQL 18 image as `samples-db`. It
initializes an empty `db_samples` database and a read-only NiFi login. The
sample schema and data can be imported as the bootstrap user. The NiFi login
can read tables the bootstrap user creates in `public`.

## Start the database

Set `POSTGRES_PASSWORD_SAMPLES` and `POSTGRES_INGEST_PASSWORD_SAMPLES` in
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
`POSTGRES_SAMPLES_JDBC_URL`, `POSTGRES_INGEST_USER_SAMPLES`, and
`POSTGRES_INGEST_PASSWORD_SAMPLES`. The default JDBC URL is
`jdbc:postgresql://samples-db:5432/db_samples`.
