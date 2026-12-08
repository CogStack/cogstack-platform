# PostgreSQL

The Compose service and container are both named `cogstack-databank-pgsql`.
PostgreSQL 18 serves the `db_samples` database with a read-only NiFi login.
Set `POSTGRES_CONTAINER_NAME` for a second instance on the same Docker host.

## Start the database

Set `POSTGRES_PASSWORD_SAMPLES` and `POSTGRES_INGEST_PASSWORD` in
[`deployment/env/authentication.env`](../../deployment/env/authentication.env)
or export them in your shell. Use distinct bootstrap and ingestion usernames.
Set `POSTGRES_AUTH_FILE` to an absolute path to use a private copy of the auth
file. Database settings and network names are in [`env/`](env/).

After [preparing the TLS certificate](#require-tls), run these commands from the repository root.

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

## Require TLS

Run `make -C apps/pgsql/docker cert` from the repository root to issue a
certificate for `cogstack-databank-pgsql` with the existing CogStack CA.

The default certificate directory is `deployment/security/certificates/postgresql`.
Set `SECURITY_DIR` for a custom CogStack certificate bundle or `POSTGRES_TLS_DIR`
for a custom PostgreSQL certificate directory. The default JDBC URL uses
`sslmode=verify-full` with NiFi's mounted CogStack CA. Set `POSTGRES_TLS_DIR`
to an empty value for plaintext sample runs.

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
`jdbc:postgresql://cogstack-databank-pgsql:5432/db_samples`.
