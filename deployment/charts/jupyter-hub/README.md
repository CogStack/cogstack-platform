# CogStack JupyterHub Helm Chart

## Overview

This chart deploys the upstream [`jupyterhub`](https://hub.jupyter.org/helm-chart/) Helm chart with CogStack defaults (hub/singleuser images) and optional example notebooks bundled as a ConfigMap.

## Prerequisites

- Kubernetes cluster
- Helm 3+

## Installation

From the repository root, set `JUPYTERHUB_DUMMY_AUTH_PASSWORD` in
`deployment/env/authentication.env`. For [node placement](../../README.md#node-placement),
set `JUPYTER_HUB_K3S_WHITELIST` or `JUPYTER_HUB_K3S_BLACKLIST` in
`deployment/env/jupyter-hub.env`. The list applies to the hub, proxy, user
scheduler, placeholders and newly spawned notebooks. Existing notebooks
keep their current placement until restarted.

```bash
make -C deployment helm-values jupyter-hub
make -C deployment install jupyter-hub
```

For a direct Helm install from `oci://registry-1.docker.io/cogstacksystems/jupyter-hub`
with `DummyAuthenticator`, pass a values file with
`jupyterhub.hub.config.DummyAuthenticator.password` set.

The NGINX gateway uses the `jupyter-hub` Service alias for the standard
release. The alias resolves to the upstream JupyterHub proxy. Set
`clusterDomain` to the Kubernetes DNS domain.

## Configuration

### Hub resources

Set `JUPYTER_HUB_CPU_MIN`, `JUPYTER_HUB_CPU_MAX` and `JUPYTER_HUB_RAM` in
`deployment/env/jupyter-hub.env` and run `make -C deployment helm-values jupyter-hub`.
These settings apply to the Hub container. Configure notebook pods separately
with `jupyterhub.singleuser.cpu` and `jupyterhub.singleuser.memory`.

### Change the Docker image version

The most common change is bumping the hub and single-user image tags:

```yaml
jupyterhub:
  hub:
    image:
      tag: "2.2.2"
  singleuser:
    image:
      tag: "2.2.2"
```

### JupyterHub Configuration

All configuration is passed through under the `jupyterhub.*` key (see `values.yaml` for the full default set). Commonly customized values include:

- `jupyterhub.hub.config.*` (authenticator and hub config)
- `jupyterhub.singleuser.image.*` (user image)
- `jupyterhub.proxy.service.type`

See the upstream JupyterHub documentation which lists every option [z2jh.jupyter.org](https://z2jh.jupyter.org/en/stable/resources/reference.html)

### User culling

Enable culling of idle user pods. This will delete pods that are unused and free up resources

```yaml
jupyterhub:
  cull:
    enabled: true
    every: 600
```

### Authentication

The default configuration uses the JupyterHub `DummyAuthenticator` (not for production).

One option for you may be to setup the FirstUseAuthenticator. This will let any new user login and set their own passwords.

```yaml
jupyterhub:
    hub:
        config:
        JupyterHub:
            authenticator_class: firstuseauthenticator.FirstUseAuthenticator
        Authenticator:
            admin_users:
            - admin
```

Refer to the JupyterHub docs for other authentication settings on [z2jh](https://z2jh.jupyter.org/en/stable/administrator/authentication.html#general-configuration)

### OAuth / OIDC

JupyterHub can be setup with OAuth2 based authentication.

See [Enabling OIDC Authentication](https://github.com/CogStack/cogstack-jupyter-hub/blob/main/README.md#enabling-oidc-authentication).

## Requirements

| Repository | Name | Version |
|------------|------|---------|
| https://hub.jupyter.org/helm-chart/ | jupyterhub | 4.4.5 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| clusterDomain | string | `"cluster.local"` | Kubernetes DNS domain for the JupyterHub Service alias. |
| jupyterhub.cull.enabled | bool | `true` |  |
| jupyterhub.cull.every | int | `600` |  |
| jupyterhub.cull.timeout | int | `604800` |  |
| jupyterhub.hub.config.Authenticator.admin_users[0] | string | `"admin"` |  |
| jupyterhub.hub.config.Authenticator.allowed_users[0] | string | `"admin"` |  |
| jupyterhub.hub.config.FirstUseAuthenticator.dbm_path | string | `"/srv/jupyterhub/passwords.dbm"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.admin_groups[0] | string | `"jupyterhub-admins"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.allowed_groups[0] | string | `"jupyterhub-users"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.allowed_groups[1] | string | `"jupyterhub-admins"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.auth_state_groups_key | string | `"oauth_user.groups"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.authorize_url | string | `"http://keycloak.cogstack.localhost/realms/cogstack-realm/protocol/openid-connect/auth"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.manage_groups | bool | `true` |  |
| jupyterhub.hub.config.GenericOAuthenticator.oauth_callback_url | string | `"https://jupyter.cogstack/hub/oauth_callback"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.scope[0] | string | `"openid"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.scope[1] | string | `"profile"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.scope[2] | string | `"email"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.scope[3] | string | `"groups"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.token_url | string | `"http://keycloak:8080/realms/cogstack-realm/protocol/openid-connect/token"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.userdata_url | string | `"http://keycloak:8080/realms/cogstack-realm/protocol/openid-connect/userinfo"` |  |
| jupyterhub.hub.config.GenericOAuthenticator.username_claim | string | `"preferred_username"` |  |
| jupyterhub.hub.config.JupyterHub.authenticate_prometheus | bool | `false` | Allow /hub/metrics to be scraped without authentication |
| jupyterhub.hub.config.JupyterHub.authenticator_class | string | `"firstuseauthenticator.FirstUseAuthenticator"` |  |
| jupyterhub.hub.config.KubeSpawner.http_timeout | int | `720` |  |
| jupyterhub.hub.config.KubeSpawner.notebook_dir | string | `"/home/jovyan/work"` |  |
| jupyterhub.hub.config.KubeSpawner.start_timeout | int | `720` |  |
| jupyterhub.hub.config.Spawner.default_url | string | `"/lab/"` |  |
| jupyterhub.hub.extraEnv.CLUSTER_DOMAIN | string | `"cluster.local"` |  |
| jupyterhub.hub.extraEnv.JUPYTERHUB_DOCKER_ENABLE_GPU_SUPPORT | string | `"false"` |  |
| jupyterhub.hub.extraEnv.JUPYTERHUB_DOCKER_SELECT_NOTEBOOK_IMAGE_ALLOWED | string | `"false"` |  |
| jupyterhub.hub.extraEnv.JUPYTER_HUB_IMAGE_RELEASE_VERSION | string | `"2.8.1"` |  |
| jupyterhub.hub.extraEnv.JUPYTER_HUB_SINGLEUSER_RESOURCE_ALLOCATION_ADMIN_CPU_LIMIT | string | `"2"` |  |
| jupyterhub.hub.extraEnv.JUPYTER_HUB_SINGLEUSER_RESOURCE_ALLOCATION_ADMIN_RAM_LIMIT | string | `"4g"` |  |
| jupyterhub.hub.extraEnv.JUPYTER_HUB_SINGLEUSER_RESOURCE_ALLOCATION_USER_CPU_LIMIT | string | `"2"` |  |
| jupyterhub.hub.extraEnv.JUPYTER_HUB_SINGLEUSER_RESOURCE_ALLOCATION_USER_RAM_LIMIT | string | `"2g"` |  |
| jupyterhub.hub.extraPodSpec | object | `{}` |  |
| jupyterhub.hub.image.name | string | `"cogstacksystems/jupyter-hub"` |  |
| jupyterhub.hub.image.pullPolicy | string | `"IfNotPresent"` |  |
| jupyterhub.hub.image.tag | string | `"2.8.1"` |  |
| jupyterhub.hub.networkPolicy.ingress[0].from[0].podSelector.matchLabels."app.kubernetes.io/name" | string | `"prometheus"` |  |
| jupyterhub.hub.networkPolicy.ingress[0].ports[0].port | string | `"http"` |  |
| jupyterhub.hub.networkPolicy.ingress[0].ports[0].protocol | string | `"TCP"` |  |
| jupyterhub.hub.resources | object | `{"limits":{"cpu":"1","memory":"1Gi"},"requests":{"cpu":"0.5","memory":"1Gi"}}` | CPU and memory for the Hub container. |
| jupyterhub.prePuller.continuous.enabled | bool | `false` |  |
| jupyterhub.prePuller.hook | object | `{"enabled":false}` | Enable pulling the singleuser image before they are used to improve startup time |
| jupyterhub.proxy.chp.extraPodSpec | object | `{}` |  |
| jupyterhub.proxy.service.type | string | `"ClusterIP"` |  |
| jupyterhub.proxy.traefik.extraPodSpec | object | `{}` |  |
| jupyterhub.scheduling.corePods.nodeAffinity.matchNodePurpose | string | `"prefer"` |  |
| jupyterhub.scheduling.userScheduler.extraPodSpec | object | `{}` |  |
| jupyterhub.scheduling.userScheduler.replicas | int | `1` |  |
| jupyterhub.singleuser.extraEnv.HOME | string | `"/home/jovyan"` |  |
| jupyterhub.singleuser.extraEnv.JUPYTER_ALLOW_ROOT | string | `"true"` |  |
| jupyterhub.singleuser.extraNodeAffinity.required | list | `[]` |  |
| jupyterhub.singleuser.extraPodConfig | object | `{"securityContext":{"runAsGroup":0,"runAsUser":0}}` | Extra arguments passed to jupyterhub-singleuser |
| jupyterhub.singleuser.fsGid | int | `0` |  |
| jupyterhub.singleuser.image.name | string | `"cogstacksystems/jupyter-singleuser"` |  |
| jupyterhub.singleuser.image.pullPolicy | string | `"IfNotPresent"` |  |
| jupyterhub.singleuser.image.tag | string | `"2.8.1"` |  |
| jupyterhub.singleuser.lifecycleHooks.postStart | object | `{"exec":{"command":["sh","-c","if [ ! -f /home/jovyan/work/.notebooks_initialized ]; then\n  echo \"First run - copying notebooks and medcat-scripts...\";\n  mkdir -p /home/jovyan/work;\n  cp -r /srv/jupyterhub/notebooks/. /home/jovyan/work/;\n  if [ -d /srv/jupyterhub/medcat-scripts ]; then cp -r /srv/jupyterhub/medcat-scripts /home/jovyan/work/; fi;\n  grep -q \"cd /home/jovyan/work\" /home/jovyan/.bashrc 2>/dev/null || echo \"cd /home/jovyan/work\" >> /home/jovyan/.bashrc;\n  mkdir -p /home/jovyan/scratch && chmod 0777 /home/jovyan/scratch;\n  touch /home/jovyan/work/.notebooks_initialized;\n  echo \"Notebooks initialized successfully\";\nelse\n  echo \"Notebooks already initialized - skipping\";\nfi\n"]}}` | Lifecycle hook to copy notebooks from image to PVC on first run |
| jupyterhub.singleuser.networkPolicy.enabled | bool | `false` |  |
| jupyterhub.singleuser.storage.capacity | string | `"5Gi"` | Capacity of the storage for the user pods. |
| jupyterhub.singleuser.storage.extraVolumeMounts.jupyter-examples.mountPath | string | `"/home/jovyan/work/examples"` |  |
| jupyterhub.singleuser.storage.extraVolumeMounts.jupyter-examples.name | string | `"jupyter-examples"` |  |
| jupyterhub.singleuser.storage.extraVolumeMounts.jupyter-examples.readOnly | bool | `true` |  |
| jupyterhub.singleuser.storage.extraVolumes | object | `{"jupyter-examples":{"configMap":{"name":"jupyter-examples"},"name":"jupyter-examples"}}` | NOTE: Prefer dictionary-form here to avoid Helm merge issues when this subchart is configured by a parent chart. |
| jupyterhub.singleuser.uid | int | `0` |  |
| serviceMonitor | object | `{"enabled":false,"interval":"30s","labels":{},"path":"/hub/metrics","port":"hub","scheme":"http","tlsConfig":{}}` | Create a Prometheus ServiceMonitor for the JupyterHub. Requires the Prometheus Operator to be installed |
| serviceMonitor.enabled | bool | `false` | Set to true to enable creation of a ServiceMonitor resource |
| serviceMonitor.interval | string | `"30s"` | Frequency at which Prometheus will scrape metrics. |
| serviceMonitor.labels | object | `{}` | Additional labels to be added to the ServiceMonitor |
| serviceMonitor.path | string | `"/hub/metrics"` | HTTP path where metrics are exposed. |
| serviceMonitor.port | string | `"hub"` | Named port the serviceMonitor will scrape. |
| serviceMonitor.scheme | string | `"http"` | Scheme to use for scraping. |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v1.14.2](https://github.com/norwoodj/helm-docs/releases/v1.14.2)
