# PostgreSQL

The chart runs one PostgreSQL 18 instance with a persistent volume. Clients in
the same namespace connect to `cogstack-databank-pgsql:5432`. The default
database is `db_samples` and starts empty.

## Install

Set `POSTGRES_USER_SAMPLES` and `POSTGRES_PASSWORD_SAMPLES` in
`deployment/env/authentication.env`. Run from the repository root.

```bash
make -C deployment setup-k3s-namespace
source deployment/env/general.env
source deployment/env/authentication.env
kubectl -n "$KUBE_NAMESPACE" create secret generic pgsql-auth \
  --from-literal=POSTGRES_USER="${POSTGRES_USER_SAMPLES:?Set POSTGRES_USER_SAMPLES}" \
  --from-literal=POSTGRES_PASSWORD="${POSTGRES_PASSWORD_SAMPLES:?Set POSTGRES_PASSWORD_SAMPLES}"
make -C deployment helm-values pgsql
make -C deployment install pgsql
```

`helm-values` reads the image and database name from `deployment/env/pgsql.env`.
Use a Helm values override to set `persistence.size` and
`persistence.storageClassName` before installing. The StatefulSet retains the
data claim when removed with `make -C deployment uninstall pgsql`.
