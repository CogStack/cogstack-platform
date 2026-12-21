# PostgreSQL

The chart runs one PostgreSQL 18 instance with a persistent volume. Clients in
the same namespace connect to `cogstack-databank-pgsql:5432`. The default
database is `cogstack` and starts empty.

## Install

Set `POSTGRES_INGEST_USER` and `POSTGRES_INGEST_PASSWORD` in
`deployment/env/authentication.env`. Choose a login name other than `postgres`.
Run from the repository root.

```bash
make -C deployment setup-k3s-namespace
source deployment/env/general.env
source deployment/env/authentication.env
kubectl -n "$KUBE_NAMESPACE" create secret generic pgsql-auth \
  --from-literal=POSTGRES_INGEST_USER="${POSTGRES_INGEST_USER:?Set POSTGRES_INGEST_USER}" \
  --from-literal=POSTGRES_INGEST_PASSWORD="${POSTGRES_INGEST_PASSWORD:?Set POSTGRES_INGEST_PASSWORD}"
make -C deployment helm-values pgsql
make -C deployment install pgsql
```

`helm-values` reads the image, database name, sample settings and
[node placement](../../README.md#node-placement) from `deployment/env/pgsql.env`.
Set `PGSQL_K3S_WHITELIST` or `PGSQL_K3S_BLACKLIST` before rendering.
Use a Helm values override to set `persistence.size` and
`persistence.storageClassName` before installing. The StatefulSet retains the
data claim when removed with `make -C deployment uninstall pgsql`.

## Load sample data

On a fresh claim, `POSTGRES_SAMPLES_INGEST=1` creates `db_samples` alongside
`cogstack` and grants the configured login read access. Before running the
install commands, export the flag and the absolute path to `apps/pgsql/pgsamples`
on the K3s node. Use the same path on each eligible node.

```bash
export POSTGRES_SAMPLES_INGEST=1
export POSTGRES_SAMPLES_DIR=/srv/cogstack-platform/apps/pgsql/pgsamples
```

Existing claims retain their databases and passwords. For an existing deployment,
use its database name in `POSTGRES_DB` and supply its existing login in the
`POSTGRES_INGEST_*` Secret keys.
