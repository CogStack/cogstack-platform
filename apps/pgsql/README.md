# PostgreSQL

The Compose service and container are both named `cogstack-databank-pgsql`.
PostgreSQL 18 initializes a generic database named `cogstack` by default.
Set `POSTGRES_CONTAINER_NAME` for a second instance on the same Docker host.

## Start the database

Set `POSTGRES_INGEST_USER` and `POSTGRES_INGEST_PASSWORD` in
[`deployment/env/authentication.env`](../../deployment/env/authentication.env)
or export them in your shell. The login owns `POSTGRES_DB` and can read the
sample database when it is loaded. Use a login name other than `postgres`,
which administers the instance over the local Unix socket.
Set `POSTGRES_AUTH_FILE` to an absolute path to use a private copy of the auth
file. Database settings and network names are in [`env/`](env/).

After [preparing the TLS certificate](#require-tls), run these commands from the repository root.

```bash
make -C apps/pgsql/docker check-config
make -C apps/pgsql/docker start
```

The default app joins `cogstack-net` and publishes the database at
`127.0.0.1:5554`. `start-dev` joins the same `cogstack-net` network and uses its own Compose
volume. `start-prod` joins an existing `cogstack-net` and shares the default
volume. The matching `stop`, `stop-dev` and `stop-prod` targets retain the data.

PostgreSQL sets up databases and the login on first initialization. For an
existing volume, set `POSTGRES_DB` to its database name and use its existing
ingestion credentials. Apply any password changes in PostgreSQL before
updating the env file.

## Require TLS

Run `make -C deployment cert pgsql` from the repository root to issue a
certificate for `cogstack-databank-pgsql` with the existing CogStack CA.

The issuer writes `server.crt` and `server.key` to the same directory Docker
mounts for PostgreSQL. It is `certificates/postgresql` under the shared
`SECURITY_DIR`, which defaults to `deployment/security`. Set `POSTGRES_TLS`
to an empty value for plaintext sample runs.

## Load sample data

Set `POSTGRES_SAMPLES_INGEST=1` to create and populate `db_samples` alongside
the generic database on a fresh volume. `POSTGRES_SAMPLES_DIR` defaults to the
bundled `../pgsamples` directory. [Sample bundle](pgsamples/)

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
The JDBC `sslrootcert` setting points to the CogStack root CA mounted in NiFi.
NiFi uses it to verify the certificate presented by PostgreSQL and checks the
database hostname with `sslmode=verify-full`.

```text
jdbc:postgresql://cogstack-databank-pgsql:5432/db_samples?sslmode=verify-full&sslrootcert=/security/certificates/root/root-ca.pem
```
