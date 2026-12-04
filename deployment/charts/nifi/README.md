# CogStack NiFi Helm chart

Deploys the CogStack Apache NiFi image with a StatefulSet, cluster-internal HTTP
Services, and persistent storage for configuration and NiFi repositories.
NGINX handles HTTPS and login for the UI and API. [NGINX chart](../nginx/README.md)

## Prerequisites

Run `make -C deployment k3s-load-auth SERVICE=nifi` to create or update `nifi-auth` with
the NiFi flow encryption key and the NGINX `htpasswd` entry. Set
`NIFI_SINGLE_USER_CREDENTIALS_USERNAME` and `NIFI_SINGLE_USER_CREDENTIALS_PASSWORD`
in the environment or `deployment/env/authentication.env`. The loader uses
OpenSSL and prompts for a deployment password if needed. It preserves the
existing `NIFI_SENSITIVE_PROPS_KEY` when upgrading.

The namespace needs a StorageClass or persistent volumes for the chart's claims.
NiFi grants full access in HTTP mode. Use a cluster that enforces
NetworkPolicy so the chart can restrict access to the NGINX pods in the same
namespace.

## Render and install

Run from the platform repository root:

```bash
helm lint ./deployment/charts/nifi
helm template cogstack-nifi ./deployment/charts/nifi --namespace cogstack
helm upgrade --install cogstack-nifi ./deployment/charts/nifi \
  --namespace cogstack --create-namespace
```

Pass deployment overrides with `-f /path/to/nifi-values.yaml`. The default image
is `cogstacksystems/nifi:latest`; set `image.tag` to the image release
required by the deployment.

Use the NGINX `/nifi/` and `/nifi-api/` routes with HTTP Basic authentication.

## Persistent configuration and data

The chart creates six PVCs per replica by default. Set their sizes in
`apps/nifi/env/nifi.env` using Kubernetes quantities such as `200Gi`.
[NiFi environment settings](../../../apps/nifi/README.md#environment-files)

| Volume | Environment variable | Size per replica |
| --- | --- | --- |
| `flowfile_repository` | `NIFI_K3S_FLOWFILE_VOLUME_SIZE` | `20Gi` |
| `content_repository` | `NIFI_K3S_CONTENT_VOLUME_SIZE` | `100Gi` |
| `provenance_repository` | `NIFI_K3S_PROVENANCE_VOLUME_SIZE` | `50Gi` |
| `database_repository` | `NIFI_K3S_DATABASE_VOLUME_SIZE` | `5Gi` |
| `state` | `NIFI_K3S_STATE_VOLUME_SIZE` | `5Gi` |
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
and readiness probes use NiFi's loopback HTTP endpoint.

### Three-claim layout

For a new installation, pass a Helm values file with the shared claim size.

```yaml
persistence:
  volumes:
    shared:
      size: 65Gi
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

Run `make -C deployment helm-values CHART=nifi` to render `values.env.yaml` using
`deployment/env/nifi.env`, which links to `apps/nifi/env/nifi.env`. Set
`NIFI_K3S_WHITELIST` to comma-separated names from `kubectl get nodes` to
populate `allowedNodes`. An empty list allows any otherwise eligible node.

## Resource names

The `cogstack-nifi` StatefulSet uses `cogstack-nifi-headless` for pod DNS. NGINX
connects to the `cogstack-nifi` ClusterIP Service on its fixed port `8080`. The
Service forwards to the pod's named `http` port, set by `nifi.internalPort`.
Use separate namespaces for independent deployments.

Upgrades from the previous Service names require recreating the StatefulSet and
the old `cogstack-nifi` headless Service. Keep the existing PVCs for the recreated
StatefulSet.
