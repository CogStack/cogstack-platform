# CogStack deployment

Run these commands from `deployment/`. Run `make` to see the available commands.

## Deploy both stacks

After `make setup-all` succeeds, set the certificate store passwords and
provide deployment credentials. For a custom NGINX hostname or IP, set
`NGINX_TLS_SANS` in `env/certificates.env` with `DNS:` or `IP:` prefixes.
[Environment settings](#environment-settings)

```bash
make cert
make install
```

`make cert` generates the Kubernetes certificate bundle. `make install`
renders Helm values, applies the TLS Secrets, runtime ConfigMaps, and
authentication Secrets, then installs or upgrades both stacks.

## On-premises setup

Use a Debian, Ubuntu, or RHEL server with a full repository checkout, systemd,
network access, Bash, GNU Make, and `sudo`.

Before installing, edit the K3s server settings in
[`config.yaml`](infrastructure/k3s/config.yaml) and `candidatePaths` in
[`storage.yaml`](infrastructure/k3s/storage.yaml) for your environment.
[Storage behaviour and retries](scripts/README.md#local-storage)

`setup-all` runs `setup-install-pre-requisites`, `setup-k3s-cluster-init`,
`setup-k3s-namespace`, and `setup-verify` in order. It installs the host tools,
Docker, K3s, and Helm, then creates the namespace from `env/general.env`.

- For an existing cluster, point `KUBECONFIG` at it and run
  `make setup-k3s-namespace`. The cluster needs Traefik with its CRDs,
  NetworkPolicy enforcement, and a StorageClass for NiFi and OpenSearch.
  [Kubeconfig setup](scripts/README.md#kubectl-access)
- If Docker verification reports a group permission error, sign in again, set
  `KUBECONFIG`, and run `make setup-verify`. For multiple servers, use the
  [SSH cluster setup guide](scripts/README.md#set-up-a-cluster-over-ssh).

### Generate certificates

Set `SECURITY_DIR` to use an existing bundle or write certificates to a different
directory. It defaults to `deployment/security`, with the bundle under
`certificates/`. Use `make cert nginx` to issue an NGINX certificate from
the existing CA, then `make k3s-load-certs nginx` to apply it.
[Certificate targets](scripts/README.md#certificates)

The generator refuses to overwrite existing files. To reissue a certificate,
move the existing `certificates/nginx/` directory to a backup location, preserve
the existing CA, and rerun the generation and loading commands above. Restart
the `cogstack-nginx` Deployment after loading the Secret to use the new certificate.

## Environment settings

| File | Settings used by the deployment |
| --- | --- |
| `env/general.env` | `KUBE_NAMESPACE` (default `cogstack`), `CLUSTER_DOMAIN`, and optional `COGSTACK_PUBLIC_IP` for NAT or an external load balancer. |
| `env/certificates.env` | `SECURITY_DIR`, `NGINX_TLS_SANS`, and certificate store passwords. |
| `env/authentication.env` | NiFi login, OpenSearch account passwords, and `JUPYTERHUB_DUMMY_AUTH_PASSWORD` for the JupyterHub demo login. |
| `env/nifi.env` | `NIFI_UID`, `NIFI_GID`, `NIFI_CPU_MIN`, `NIFI_CPU_MAX`, `NIFI_RAM`, `NIFI_JVM_HEAP_INIT`, `NIFI_JVM_HEAP_MAX`, `NIFI_INTERNAL_PORT`, [node placement](charts/nifi/README.md#node-placement) (`NIFI_K3S_WHITELIST` or `NIFI_K3S_BLACKLIST`), `NIFI_K3S_STORAGE_CLASS`, and `NIFI_K3S_*_VOLUME_SIZE`. [NiFi storage settings](charts/nifi/README.md#persistent-configuration-and-data) |
| `env/nginx.env` | Gateway listener (`NGINX_GATEWAY_PORT`), public hostnames, `NGINX_CPU_MIN`, `NGINX_CPU_MAX`, and `NGINX_RAM`. |
| [`env/ocr-service.env`](env/ocr-service.env) | [OCR image and runtime settings](charts/ocr-service/README.md#configuration), `OCR_SERVICE_PORT` (also used by NGINX), CPU and memory requests and limits, and temporary storage size. |
| `env/opensearch.env` | `OPENSEARCH_K3S_REPLICA_COUNT`, [node placement](charts/opensearch/README.md#replicas) (`OPENSEARCH_K3S_WHITELIST` or `OPENSEARCH_K3S_BLACKLIST`), `OPENSEARCH_K3S_VOLUME_SIZE`, `OPENSEARCH_K3S_STORAGE_CLASS`, `OPENSEARCH_CPU_MIN`, `OPENSEARCH_CPU_MAX`, `OPENSEARCH_RAM`, `OPENSEARCH_JAVA_OPTS`, and `OPENSEARCH_LOG_LEVEL`. |
| `env/opensearch-dashboards.env` | `OPENSEARCH_DASHBOARDS_CPU_MIN`, `OPENSEARCH_DASHBOARDS_CPU_MAX`, and `OPENSEARCH_DASHBOARDS_RAM`. |
| `env/medcat-service.env` | `MEDCAT_SERVICE_CPU_MIN`, `MEDCAT_SERVICE_CPU_MAX`, and `MEDCAT_SERVICE_RAM` per model container. |
| `env/medcat-trainer.env` | `MEDCAT_TRAINER_CPU_MIN`, `MEDCAT_TRAINER_CPU_MAX`, and `MEDCAT_TRAINER_RAM` for the Trainer container. |
| `env/jupyter-hub.env` | `JUPYTER_HUB_CPU_MIN`, `JUPYTER_HUB_CPU_MAX`, and `JUPYTER_HUB_RAM` for the Hub container. |
| `env/cohorter.env` | `COHORTER_CPU_MIN`, `COHORTER_CPU_MAX`, and `COHORTER_RAM` per WebApp and NL2DSL container. |
| `env/openbao.env` | `OPENBAO_CPU_MIN`, `OPENBAO_CPU_MAX`, and `OPENBAO_RAM` for the OpenBao server. |

`make prepare` and the full install read login credentials from
`env/authentication.env` by default. OpenSearch also accepts a private
file through `OPENSEARCH_AUTH_FILE`. Set
`NIFI_SINGLE_USER_CREDENTIALS_USERNAME` and `NIFI_SINGLE_USER_CREDENTIALS_PASSWORD`
for NiFi, `OPENSEARCH_KIBANA_PASSWORD` for the Dashboards service account, and
`OPENSEARCH_ANALYST_PASSWORD` to sign in to Dashboards as `cogstack_user`.
Set a private `NIFI_SENSITIVE_PROPS_KEY` before creating `nifi-auth`.
Subsequent login updates preserve the existing key.
[NiFi TLS setup and upgrades](charts/nifi/README.md#prerequisites)

### Published image versions

After OCR, NiFi or JupyterHub publishes a release, the
[`update_image_version` workflow](../.github/workflows/update_image_version.yml)
pulls the versioned images for Linux amd64 and arm64. JupyterHub requires both
the Hub and the default notebook image. If any pull fails, the current versions
stay in place.

The workflow opens a PR for the shared `.env` file and generated Helm defaults
after the checks pass. To retry or catch up on an existing release, run
`update_image_version` on `main` in GitHub Actions and select the app.

### Node placement

Run `kubectl get nodes -L kubernetes.io/hostname` and copy values from the
**HOSTNAME** column. In each service's env file, set one comma-separated
list. A whitelist allows only those hosts. A blacklist excludes those hosts
and allows newly added hosts by default. Leave both empty to allow all
otherwise eligible hosts.

| Chart and settings file | Whitelist | Blacklist |
| --- | --- | --- |
| [nifi](env/nifi.env) | `NIFI_K3S_WHITELIST` | `NIFI_K3S_BLACKLIST` |
| [pgsql](env/pgsql.env) | `PGSQL_K3S_WHITELIST` | `PGSQL_K3S_BLACKLIST` |
| [opensearch](env/opensearch.env) | `OPENSEARCH_K3S_WHITELIST` | `OPENSEARCH_K3S_BLACKLIST` |
| [opensearch-dashboards](env/opensearch-dashboards.env) | `OPENSEARCH_DASHBOARDS_K3S_WHITELIST` | `OPENSEARCH_DASHBOARDS_K3S_BLACKLIST` |
| [jupyter-hub](env/jupyter-hub.env) | `JUPYTER_HUB_K3S_WHITELIST` | `JUPYTER_HUB_K3S_BLACKLIST` |
| [medcat-trainer](env/medcat-trainer.env) | `MEDCAT_TRAINER_K3S_WHITELIST` | `MEDCAT_TRAINER_K3S_BLACKLIST` |
| [medcat-service](env/medcat-service.env) | `MEDCAT_SERVICE_K3S_WHITELIST` | `MEDCAT_SERVICE_K3S_BLACKLIST` |
| [ocr-service](env/ocr-service.env) | `OCR_SERVICE_K3S_WHITELIST` | `OCR_SERVICE_K3S_BLACKLIST` |
| [observability](env/observability.env) | `OBSERVABILITY_K3S_WHITELIST` | `OBSERVABILITY_K3S_BLACKLIST` |
| [openbao](env/openbao.env) | `OPENBAO_K3S_WHITELIST` | `OPENBAO_K3S_BLACKLIST` |

For example, pin PostgreSQL to a single host by setting
`PGSQL_K3S_WHITELIST=db-01` in `env/pgsql.env`. To keep OCR off both database
hosts, set `OCR_SERVICE_K3S_BLACKLIST=db-01,db-02` in `env/ocr-service.env`.
After editing, render and upgrade each affected chart from `deployment/`.

```bash
make helm-values pgsql && make install pgsql
make helm-values ocr-service && make install ocr-service
kubectl -n cogstack get pods -o wide
```

`make helm-values` replaces the chart's `values.yaml`. It rejects conflicting
lists, empty entries and invalid labels. An individual `make install <chart>`
uses the rendered file. Helm overrides can change the generated affinity.

These rules use required node affinity. If no eligible host can mount a pod's
volumes, the pod stays Pending. Check that a single hostname is unique before
pinning a workload. Changing a node label does not evict a running pod.
OpenSearch requires at least one distinct eligible hostname per replica.

The list applies to the whole release, including new JupyterHub notebooks
and MedCAT Trainer's bundled database, Solr and ZooKeeper. Observability also
restricts Node Exporter, so it only collects host metrics on eligible nodes.
Standalone PostgreSQL and OpenSearch Dashboards have independent lists.

## Install the applications

Run `make prepare` to render values and apply Kubernetes configuration for both
stacks in a separate step. For chart-specific prerequisites, see the
[chart guides](charts/README.md#kubernetes-https-entry-point).

| Makefile command | What it installs or upgrades |
| --- | --- |
| `make install nifi-stack` | NiFi, then NGINX for the HTTPS UI and API. |
| `make install opensearch-stack` | OpenSearch, then Dashboards. |
| `make install nifi` | The NiFi StatefulSet. Use NGINX for HTTPS access. |
| `make install nginx` | The HTTPS gateway for the backends you deploy. |
| `make install opensearch` | The OpenSearch cluster and its REST API. |
| `make install opensearch-dashboards` | Dashboards. Install OpenSearch first. |
| `make install observability` | The [monitoring stack](charts/observability/README.md), including Grafana and Prometheus. |
| `make install openbao` | A [persistent OpenBao server](charts/openbao/README.md). Prepare TLS first, then initialize and unseal it. |

`HELM_TIMEOUT` defaults to `10m`. Set `HELM_VALUES` to a path or `-` for
standard input. For `make install opensearch-stack`, the override applies to Dashboards.
Set `BOOTSTRAP_OPENSEARCH_SECURITY=0` on that stack to reuse existing auth Secrets.
For other local charts, pass the directory name under `charts/` to `make install`.

### Standalone JupyterHub

`make install` does not install JupyterHub. Run `make install jupyter-hub`
separately with the namespace from `env/general.env`
in place. Use `make setup-k3s-namespace` to create the namespace if needed.
The installer reads `JUPYTERHUB_DUMMY_AUTH_PASSWORD` from `env/authentication.env`.
The target stages the chart in a writable temporary directory, so it works
from a read-only checkout.
[JupyterHub chart values](charts/jupyter-hub/values.yaml)

### Update configuration

| Makefile command | Values for the selector |
| --- | --- |
| `make helm-values nginx` | `all` (default) or any chart with a `values.env.yaml` template |
| `make k3s-load-certs nginx` | `all` (default), `nginx`, `nifi`, `opensearch` |
| `make k3s-load-env opensearch` | `all` (default), `opensearch` |
| `make k3s-load-auth nifi` | `all` (default), `nifi`, `opensearch`, `opensearch-dashboards` |

### Uninstall and clean up

Use `make uninstall <chart-or-stack>` with any named chart or stack accepted by
`make install`. Uninstall requires an explicit name and excludes `all`.
NiFi, OpenSearch and PostgreSQL retain their PVCs for reinstallation.
To delete PVCs after uninstalling, run `make k3s-delete-volumes <service>`.
Choose one of `opensearch`, `nifi`, `pgsql`, `openbao`, `medcat-trainer`,
`jupyter-hub`, `cohorter`, or `hapi-fhir`.

Use `make k3s-delete-auth <service>` to remove the selected authentication
Secrets. It accepts the same service names as `k3s-load-auth`. Pass `all` to
delete all authentication Secrets.

Use `make k3s-delete-env opensearch` to remove `opensearch-env` or
`make k3s-delete-env all` to remove all ConfigMaps created by `k3s-load-env`.
Helm-managed ConfigMaps are unaffected.

To delete a single ConfigMap by its exact name in `KUBE_NAMESPACE`, run
`make k3s-delete-configmap <name>` (for example, `make k3s-delete-configmap opensearch-env`).
This also works for Helm-managed ConfigMaps. A missing ConfigMap is ignored.

Use `make delete-cert nginx` to remove an entire local certificate bundle
after confirming the prompt. Choose `nifi`, `opensearch`, `nginx`, or `all`.
`make delete-cert all` also removes the root CA.

## Verify and access the applications

Replace `cogstack` with your `KUBE_NAMESPACE` if you changed it.

```bash
helm list -n cogstack
kubectl -n cogstack get pods,pvc,svc
```

Check that your selected releases are deployed, their pods are ready, and their
PVCs are bound. Point `nifi.cogstack`, `jupyter.cogstack`, `dashboards.cogstack`,
and `trainer.cogstack` at Traefik's reachable external address through DNS or hosts entries. Trust
`deployment/security/certificates/root/root-ca.pem` on client machines, or the
CA from your `SECURITY_DIR` if overridden. Open:

- NiFi: `https://nifi.cogstack/`
- JupyterHub: `https://jupyter.cogstack/`
- Dashboards: `https://dashboards.cogstack/`
- MedCAT Trainer (when installed) at `https://trainer.cogstack/`

NGINX redirects NiFi, JupyterHub, and Dashboards to their application paths. OpenSearch is
available at `https://nifi.cogstack/opensearch/`.
