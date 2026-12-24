# CogStack NiFi Helm chart

Deploys the CogStack Apache NiFi image with a StatefulSet, cluster-internal HTTPS
Services, and persistent storage for configuration and NiFi repositories.
NGINX proxies the UI and API to NiFi, which handles login. [NGINX chart](../nginx/README.md)

## Prerequisites

Set `NIFI_SINGLE_USER_CREDENTIALS_USERNAME`, `NIFI_SINGLE_USER_CREDENTIALS_PASSWORD`
and a private `NIFI_SENSITIVE_PROPS_KEY` before creating `nifi-auth` with
`make -C deployment k3s-load-auth nifi`. Back up the key with your flow.
Subsequent runs update only the login. If the Secret is missing its key,
restore the original key before retrying. Restart NiFi after a login change.

The standard `make -C deployment cert` and `make -C deployment install` commands
provision TLS. To upgrade an existing stack, keep its CA and run the following
from the repository root. Skip the first command if the NiFi stores already exist.

```bash
make -C deployment cert nifi
make -C deployment k3s-load-certs nifi
make -C deployment k3s-load-certs nginx
make -C deployment install nifi-stack
```

The `nifi.tlsSecret` setting defaults to `nifi-tls`. It supplies
`nifi-keystore.jks`, `nifi-truststore.jks`, `KEYSTORE_PASSWORD`,
`TRUSTSTORE_PASSWORD` and `ca.crt`. The certificate must cover `localhost`
for readiness checks and `cogstack-nifi` for the gateway. The standalone
minimum deployment sets `nifi.tlsSecret` to an empty string to use NiFi's
generated certificate without the gateway.

The namespace needs a StorageClass or persistent volumes for the chart's claims.
Use a cluster that enforces NetworkPolicy so the chart can restrict access to
NGINX pods in the same namespace.

## Render and install

Run from the platform repository root:

```bash
helm lint ./deployment/charts/nifi
helm template cogstack-nifi ./deployment/charts/nifi --namespace cogstack
helm upgrade --install cogstack-nifi ./deployment/charts/nifi \
  --namespace cogstack --create-namespace
```

Set `image.tag` in your values file to override the NiFi release.

Sign in at `/nifi/` through NGINX. API clients can obtain a bearer token at
`/nifi-api/access/token`.

## Persistent configuration and data

By default, the chart requests 285 GiB across six PVCs per replica. Set their sizes in
`apps/nifi/env/nifi.env` using Kubernetes quantities such as `200Gi`.
[NiFi environment settings](../../../apps/nifi/README.md#environment-files)

| Volume | Environment variable | Size per replica |
| --- | --- | --- |
| `flowfile_repository` | `NIFI_K3S_FLOWFILE_VOLUME_SIZE` | `50Gi` |
| `content_repository` | `NIFI_K3S_CONTENT_VOLUME_SIZE` | `100Gi` |
| `provenance_repository` | `NIFI_K3S_PROVENANCE_VOLUME_SIZE` | `100Gi` |
| `database_repository` | `NIFI_K3S_DATABASE_VOLUME_SIZE` | `10Gi` |
| `state` | `NIFI_K3S_STATE_VOLUME_SIZE` | `20Gi` |
| `conf` | `NIFI_K3S_CONF_VOLUME_SIZE` | `5Gi` |

Set `NIFI_K3S_STORAGE_CLASS` to a named StorageClass for the claims or leave
it blank to use the cluster default.

The initialization container seeds an empty configuration claim from
`$NIFI_HOME/conf` in the image, validates the required files and records a
`.nifi-bootstrap-complete` marker. Existing verified configuration is preserved
on upgrades. An interrupted initialization or an unverified non-empty claim
requires operator recovery before NiFi starts.

Claims are retained when the StatefulSet is deleted or scaled down. Configure
storage with `persistence.storageClassName`, `persistence.accessModes` and
`persistence.volumes.<name>`. A `null` StorageClass uses the cluster default;
an empty string selects no StorageClass. Each claim can override the global
StorageClass and access modes. Kubernetes treats existing StatefulSet claim
templates as immutable.

Drivers, schemas and Python processors are bundled by the NiFi image. Startup
and readiness probes use NiFi's loopback HTTPS endpoint.

### Three-claim layout

For a new installation, pass a Helm values file with the shared claim size.

```yaml
persistence:
  volumes:
    shared:
      size: 135Gi
```

The FlowFile and content repositories keep dedicated claims. The shared claim
holds the provenance repository, database repository, local state and `conf`.
Each directory mounts at its usual NiFi path using `subPath`. The example
requests the same total capacity as the four individual claims at their default
sizes. Size it for their combined usage and use split claims if provenance
needs independent capacity or I/O.
[NiFi repository storage guidance](https://nifi.apache.org/nifi-docs/administration-guide.html#content-repository)

Use the same storage values on subsequent upgrades. Changing layouts for an
existing release requires stopping NiFi, backing up the claims, and recreating
the StatefulSet. Restore each affected directory into its target claim before
starting NiFi, including the bootstrap marker in `conf`.

## Environment-based values

Run `make -C deployment helm-values nifi` to render `values.env.yaml` using
`deployment/env/nifi.env`, which links to `apps/nifi/env/nifi.env`.
To use a different file, export `COGSTACK_NIFI_ENV_FILE` with its absolute
path for both rendering and installation. Re-render NGINX if the NiFi port changes.
The chart shares the HTTPS listener, proxy context, Site-to-Site socket,
JVM heap sizes and processor settings with Compose. The Kubernetes Service
exposes only HTTPS.

`NIFI_JVM_HEAP_INIT` and `NIFI_JVM_HEAP_MAX` set the initial and maximum Java
heap. For direct Helm installs, use `nifi.jvmHeapInit` and `nifi.jvmHeapMax`
(defaults `768M` and `1G`). Leave room under the container memory limit
for native allocations and Python processors.

`make -C deployment install nifi` adds the cluster's public IPs to the proxy
hosts at install time. For direct Helm installs, set `nifi.web_proxy_host`
in a local values override to include any additional addresses.

### Node placement

Run `kubectl get nodes -L kubernetes.io/hostname` and use the **HOSTNAME**
column. Check that the label is unique when pinning NiFi to one server.
For example, to run NiFi only on `worker-1`, set these values in
`apps/nifi/env/nifi.env` and substitute your server's hostname.

```bash
NIFI_K3S_WHITELIST=worker-1
NIFI_K3S_BLACKLIST=
```

To allow either of two hosts, set `NIFI_K3S_WHITELIST=worker-1,worker-2`.
To exclude those hosts instead, clear the whitelist and set
`NIFI_K3S_BLACKLIST=worker-1,worker-2`. Leave both lists empty for no
restriction. Rendering fails if both are set.

Apply the change from the repository root.

```bash
make -C deployment helm-values nifi && make -C deployment install nifi
kubectl -n cogstack get pods -l app=cogstack-nifi -o wide
```

The scheduler enforces the list through required node affinity. If the only
allowed host is unavailable, a replacement pod stays Pending. Make sure the
selected host can mount the PVCs and any configured local assets directory.

For direct Helm installs, the chart accepts Kubernetes `affinity`,
`nodeSelector` and `tolerations` at the top level of the values file.

## Resource names

The `cogstack-nifi` StatefulSet uses `cogstack-nifi-headless` for pod DNS. NGINX
connects over HTTPS to the `cogstack-nifi` ClusterIP Service on
`nifi.internalPort` (default `8443`). The Service forwards to the pod's named
`http` port.
Use separate namespaces for independent deployments.

Upgrades from the previous Service names require recreating the StatefulSet and
the old `cogstack-nifi` headless Service. Keep the existing PVCs for the recreated
StatefulSet.
