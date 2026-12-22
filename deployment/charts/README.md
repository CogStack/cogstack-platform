# Helm charts

Reusable deployment charts for CogStack. Each chart sits directly under this
directory and declares its package name in `Chart.yaml`.
Folder names use component names, such as `medcat-service` and `jupyter-hub`.

## Kubernetes HTTPS entry point

Deploy the four standalone charts in the same namespace. Traefik forwards TLS
connections to NGINX, which terminates HTTPS for the stack. NGINX connects to
NiFi over HTTPS and to OpenSearch and Dashboards over HTTP.

- **NiFi (`nifi/`)** runs Apache NiFi as a StatefulSet with persistent storage
  for flow configuration and repositories. A NetworkPolicy restricts its
  internal HTTPS port `8443` to NGINX pods. Users reach the UI at `/nifi/` and the
  API at `/nifi-api/`. [NiFi chart](nifi/README.md)
- **NGINX (`nginx/`)** exposes an internal `ClusterIP` Service on port `443`
  behind Traefik and terminates TLS with the `nginx-tls` Secret. NiFi handles its
  own login using credentials from `nifi-auth`. [NGINX chart](nginx/README.md)
- **OpenSearch (`opensearch/`)** runs a StatefulSet with persistent storage.
  OpenSearch Security controls access to the HTTP REST API on port `9200`, which
  NGINX exposes at `/opensearch/`. The `opensearch-node-tls` Secret secures node
  transport on port `9300`. [OpenSearch chart](opensearch/README.md)
- **OpenSearch Dashboards (`opensearch-dashboards/`)** serves the UI over HTTP
  on port `5601` behind NGINX at `/dashboards/`. It connects to OpenSearch using
  the `dashboards-auth` service account Secret. Users sign in with their
  OpenSearch accounts. [OpenSearch Dashboards chart](opensearch-dashboards/README.md)

### Install the standalone charts

For a custom NGINX endpoint, set `NGINX_TLS_SANS` with `DNS:` or `IP:` prefixes.
Supply your deployment credentials. The OpenSearch loader uses `htpasswd`
(`apache2-utils` on Debian/Ubuntu or `httpd-tools` on RHEL). Follow the host
prerequisites, then run these commands from the repository root.
[On-premises deployment guide](../README.md)

```bash
make -C deployment setup-k3s-namespace
make -C deployment cert
make -C deployment install
```

Install JupyterHub separately with `make -C deployment install jupyter-hub`.

Run `make -C deployment k3s-load-auth nifi` before upgrading NiFi and NGINX
together to populate the native login credentials in `nifi-auth`.
OpenSearch upgrades also require the bootstrap Secret and preparation of
administrative access when using an admin certificate. [OpenSearch upgrade details](opensearch/README.md#install)

## HAPI FHIR

`hapi-fhir/` runs a HAPI FHIR JPA server (R4) with PostgreSQL and its own single-node
OpenSearch for full-text search. Its manifests are plain Kubernetes YAML with
no Helm templating and no values. It needs the `hapi-fhir-db` Secret before
installation. [HAPI FHIR chart](hapi-fhir/README.md)

## Chart development

CI uses `Chart.lock` when present. After changing dependencies, run
`helm dependency update deployment/charts/<service>` and commit the updated lockfile.

```bash
helm lint deployment/charts/nifi deployment/charts/nginx
helm template cogstack-nifi deployment/charts/nifi --namespace cogstack
helm template cogstack-nginx deployment/charts/nginx --namespace cogstack
```

See each chart's README for the ConfigMaps, Secrets and storage needed before
installation. Run `make -C deployment helm-values <chart>` for a chart with
`values.env.yaml` to render it into `values.yaml`. The renderer reads
`deployment/env/<chart>.env` by default.
NGINX reads backend ports from the service files and gateway settings from
`nginx.env`. Docker memory sizes such as `2g` render as `2Gi`.

For [node placement](../README.md#node-placement), use the chart directory name
in uppercase with hyphens replaced by underscores. The renderer converts the
service's `_K3S_WHITELIST` or `_K3S_BLACKLIST` to a required hostname rule.
Pass `${SERVICE_K3S_AFFINITY}` to each workload's `affinity` field, replacing
`SERVICE` with the prefix. Check the dependency's values for wrapper charts.

With dependencies built, run the placement checks from the repository root.
They use Bash, Helm, `jq`, `envsubst` and [`yq`](https://github.com/kislyuk/yq)
(`pip install yq`). Omit the chart names to check every supported service.

```bash
bash deployment/scripts/tests/test_node_affinity.sh pgsql medcat-trainer
```

## Validation and releases

The Helm docs pre-commit hook updates a chart's README only when the chart has
its own `README.md.gotmpl`. Edit that template for generated READMEs.

Pull requests and pushes to `main` validate changed charts. Only a release tag
publishes a chart, selected by its `Chart.yaml` name.
Release-please registers each chart by its directory
and uses its configured component for release tags, such as
`helm-charts/nifi-v0.1.0`. The migrated charts start at `0.1.0` for their
first platform release.

The NiFi charts include `ci/ci-values.yaml` with zero replicas so chart-testing
can validate Kubernetes resource installation without deployment-owned
ConfigMaps and Secrets. Application startup and TLS checks require a separate
runtime test with those inputs supplied.

The HAPI FHIR chart has no values, so it cannot be scaled to zero. CI lints it
and skips the install test, because its pods need the `hapi-fhir-db` Secret.

To package locally, keep generated archives outside the source tree:

```bash
helm package deployment/charts/nifi --destination /tmp
helm package deployment/charts/nginx --destination /tmp
```
