# Cogstack-Jupyter-Hub

[![docker_build_jupyterhub](https://github.com/CogStack/cogstack-platform/actions/workflows/docker_build_jupyterhub.yml/badge.svg?branch=main)](https://github.com/CogStack/cogstack-platform/actions/workflows/docker_build_jupyterhub.yml)

## Introduction

This repository contains a custom Jupyter Hub Docker image with example notebooks to play with. \
The notebooks provided are usually kept up to date with the example data that has been generated using Synthea and MTSamples in the [CogStack-NiFi](https://github.com/cogstack/cogstack-nifi) repository. Additionally, the [working with cogstack](https://github.com/CogStack/working_with_cogstack) scripts are included for production use.

The custom jupyter-hub image is specified in the [CogStack-Nifi](https://github.com/CogStack/CogStack-NiFi/tree/main/services/jupyter-hub) project.

All notebooks are available in the [notebooks](./notebooks/) folder.

There are 3 images built in this repo:

    - jupyter-hub: the hub from which individual user containers are started.
    - jupyter-singleuser: image used for each user's container, an isolated environment.
    - jupyter-singleuser-gpu: same as `jupyter-singleuser` but has GPU packages.

Images are available for both x86/ARM architectures (post version 1.2.7):

    - jupyter-hub ARM64/AMD64: `cogstacksystems/jupyter-hub:latest`
    - minimal official image ARM64/AMD64: `jupyterhub/singleuser:latest`
    - jupyter-singleuser ARM64/AMD64: `cogstacksystems/jupyter-singleuser:latest`
    - jupyter-singleuser-gpu AMD64: `cogstacksystems/jupyter-singleuser-gpu:latest`

Full and more in-depth knowledge on the configuration itself is available in the primary repository [official documentation](https://cogstack-nifi.readthedocs.io/en/latest/deploy/services.html#id12).

The previous version of the jupyter notebook provided a simple but common environment for people to work on, the new version operates in a centralised manner, the hub docker container starts individual containers for each user, it also allows for easier sharing of data between users via groups (this feature needs testing).


## Usage & configuration

Compose loads [general.env](../../deployment/env/general.env), [nginx.env](../nginx/env/nginx.env), [authentication.env](../../deployment/env/authentication.env) and [jupyter-hub.env](env/jupyter-hub.env). Use `COGSTACK_GENERAL_ENV_FILE`, `COGSTACK_AUTH_ENV_FILE` and `COGSTACK_JUPYTER_HUB_ENV_FILE` to override the general, authentication and JupyterHub files.

## Python packages installed

The CPU and GPU notebook images use Python 3.14 in a virtual environment managed by `uv` at `/opt/venv`.
Top-level Python dependencies are declared in [pyproject.toml](./pyproject.toml). Exact resolved versions are pinned in [uv.lock](./uv.lock).

## Security

### First login

Docker Compose and Helm both use `FirstUseAuthenticator` by default. There is no preset password.
Before giving others access to a new Hub, sign in as `admin`. The password you enter on that first login becomes the admin password.

The Hub keeps its password database at `/srv/jupyterhub/passwords.dbm` on its persistent volume.
If you [enable OIDC](#enabling-oidc-authentication), sign in through Keycloak instead.

### Docker Compose TLS certificates

The [shared NGINX image](../nginx/README.md) serves HTTPS. Provision these files under `deployment/security`:

- `certificates/nginx/tls.crt` contains the PEM-encoded server certificate and any intermediate certificates.
- `certificates/nginx/tls.key` contains the private key. Grant the NGINX user (UID 1000) read access.

For local access at `https://jupyter.localhost:8888`, include `DNS:jupyter.localhost` in `NGINX_TLS_SANS` when generating the certificate and configure your client to trust its issuer. For other deployments, use the hostname users will visit.

To use a custom certificate bundle, export `SECURITY_DIR` as the absolute path to the parent of `certificates/` before starting the service. Compose mounts both files read-only into NGINX and fails if either is missing.

### Cookie secret

Run `make -C apps/jupyter-hub/docker jupyter-generate-cookie-secret` before first use or to replace the previously committed secret. Recreate the Hub after rotation. Existing sessions will expire.

## Setting up your own hub

This folder contains a modular Docker Compose setup for running the CogStack Jupyter Hub across multiple environments.

```text
docker/
├── docker-compose.base.yml    # Common service definitions
├── docker-compose.yml         # Default entry point and environment files
├── docker-compose.dev.yml     # Local build overlay
├── docker-compose.prod.yml    # Shared external network overlay
└── Makefile
```

### 🧩 Usage

- **Config check:** `make check-config`
- **Local:** `make start` → uses the default Compose entry point
- **Dev:** `make start-dev` → uses base + dev overrides
- **Prod:** `make start-prod` → uses base + prod overrides
- **Stop:** `make stop`, `make stop-dev`, or `make stop-prod`
- **Remove containers and keep networks** with `make delete-dev`, `make delete-prod` or `make delete-all`.
- **Remove containers and managed networks** with `make down`, `make down-dev`, `make down-prod` or `make down-all`.
- **Show images and networking:** `make show-env`
- **Follow logs** with `make logs`, `make logs-dev` or `make logs-prod`.
- **Health check:** `make health-check`
- **Stop all containers** with `make stop-all`.

Run `make help` from the `docker/` directory for all [Makefile commands](./docker/Makefile).

Default and production use the project name `jupyter-hub`; development uses
`jupyter-hub-dev`. The existing development volume names are retained.
If an earlier deployment used the generic `docker` project, stop and remove
those containers with its previous Compose configuration before starting the
new project. Preserve the named volumes. Set `JUPYTER_HUB_DEV_VOLUME_PREFIX`
to the existing volume prefix if you previously used a custom project name.

Check the repository-wide [deployment/env/general.env](../../deployment/env/general.env), set the `CPU_ARCHITECTURE` variable to whatever you need, the default for most Laptops/PCs is `amd64`, if you have an ARM laptop/device then set to `arm64`, that should suffice.

After provisioning the TLS files and cookie secret, build and start the dev stack from the repository root:

```bash
make -C apps/jupyter-hub/docker start-dev-build
```

## Deploy with Helm (Kubernetes)

The [CogStack JupyterHub chart](../../deployment/charts/jupyter-hub) wraps the upstream JupyterHub chart and uses KubeSpawner to start notebooks as Kubernetes pods. The default configuration requires a Kubernetes cluster with a default StorageClass for the Hub and notebook PVCs. In the shared CogStack deployment, Traefik forwards TLS to NGINX, which provides HTTPS at `https://jupyter.cogstack/`.

Run `make -C deployment install jupyter-hub` from the repository root to use the CogStack configuration.
If you install directly with Helm, you can pass your own values file with `-f`.

```bash
helm upgrade --install cogstack-jupyterhub ./deployment/charts/jupyter-hub \
  --namespace cogstack --create-namespace --wait --timeout 10m -f jupyterhub-values.yaml
```

The chart generates the Hub cookie secret in a Kubernetes Secret. Configure Helm deployments with an override file passed via `-f`, using `jupyterhub.hub.config` for authentication and `jupyterhub.singleuser.storage` for notebook PVCs. The shared NGINX chart handles public routing and TLS. See the [chart values](../../deployment/charts/jupyter-hub/values.yaml) and [chart README](../../deployment/charts/jupyter-hub/README.md).

The default proxy Service is internal to the cluster. To access it locally, run:

```bash
kubectl --namespace cogstack port-forward service/proxy-public 8888:80
```

Open `http://localhost:8888` and [sign in as `admin`](#first-login). Start a notebook server to check that Kubernetes can provision the user’s storage and launch the notebook pod.

### Validate the chart locally

Lint and render the manifests from the repository root before deploying. If you use an override file, pass the same `-f` argument to both checks.

```bash
helm lint ./deployment/charts/jupyter-hub
helm template cogstack-jupyterhub ./deployment/charts/jupyter-hub --namespace cogstack >/dev/null
```

CI chart validation lives in the shared [Helm workflow](../../.github/workflows/build_helm_charts.yml).

## Docker Compose access and account control

Open `https://jupyter.localhost:8888` and [sign in as `admin`](#first-login).

Creating accounts for other users is possible, just go to the admin page `https://jupyter.localhost:8888/hub/admin#/`, click on add users and follow the instructions (make sure usernames are lower-cased and DO NOT contain symbols, if usernames contain uppercase they will be converted to lower case in the creation process).

For authentication options, see the [JupyterHub authenticator documentation](https://jupyterhub.readthedocs.io/en/stable/api/auth.html).

**Users must use the "/work/"directory for their work, otherwise files might not get saved!**

## Enabling OIDC Authentication

JupyterHub can be configured to authenticate users via OAuth2/OIDC using Keycloak (or other OIDC providers). The implementation uses the `GenericOAuthenticator` from the `oauthenticator` package, which provides flexible OIDC integration.

### Configuration Steps

1. **Enable OIDC Authentication**

   For Docker Compose and `make -C deployment install jupyter-hub`, set `JUPYTERHUB_ENABLE_OIDC_AUTH=true` in [jupyter-hub.env](env/jupyter-hub.env).

2. **Configure OAuth Client Settings**

   Set `JUPYTERHUB_OAUTH_CLIENT_ID` (default `cogstack-jupyterhub`) and `JUPYTERHUB_OAUTH_CLIENT_SECRET` in a private copy of [authentication.env](../../deployment/env/authentication.env). Export `COGSTACK_AUTH_ENV_FILE` with the absolute path to that file.

   Configure the URLs and realm in [jupyter-hub.env](env/jupyter-hub.env). Leave the callback URL empty to derive it from the public NGINX hostname and port.

   | Variable | Description | Example |
   |----------|-------------|---------|
   | `JUPYTERHUB_OAUTH_CALLBACK_URL` | OAuth callback URL (must match the public NGINX URL and Keycloak config) | `https://jupyter.localhost:8888/hub/oauth_callback` |
   | `JUPYTERHUB_KEYCLOAK_URL_PUBLIC` | Browser-accessible Keycloak URL | `http://keycloak.cogstack.localhost` |
   | `JUPYTERHUB_KEYCLOAK_URL_INTERNAL` | Internal container-to-container Keycloak URL | `http://keycloak:8080` |
   | `JUPYTERHUB_KEYCLOAK_REALM` | Keycloak realm name | `cogstack-realm` |

   For Helm, run `make -C deployment helm-values jupyter-hub` after changing the URLs or realm, then `make -C deployment install jupyter-hub`.

### Keycloak Configuration Requirements

To use OIDC authentication, configure your Keycloak client with the following:

1. **Client Settings:**
   - Client Protocol: `openid-connect`
   - Access Type: `confidential`
   - Valid Redirect URIs: Must include your `JUPYTERHUB_OAUTH_CALLBACK_URL`
   - Base URL: Your JupyterHub URL

2. **Client Scopes:**
   - Enable `openid`, `profile`, `email`, and `groups` scopes

3. **Mappers:**
   - Add a Group Membership mapper to include user groups in the token
   - Ensure the mapper uses the token claim name: `groups`

4. **Groups**
   - Create groups in Keycloak: `jupyterhub-users` and `jupyterhub-admins`
   - Assign users to appropriate groups for access control

### Authentication Behavior

When OIDC is enabled:
- Users are automatically redirected to Keycloak for authentication (no local login page)
- Only users in the `jupyterhub-users` or `jupyterhub-admins` groups can access JupyterHub
- Users in the `jupyterhub-admins` group receive admin privileges in JupyterHub
- Group-based authorization is enabled by default

### Network Architecture

The configuration uses separate URLs for different network paths:
- **`JUPYTERHUB_KEYCLOAK_URL_PUBLIC`**: Used for browser redirects (authorize endpoint)
- **`JUPYTERHUB_KEYCLOAK_URL_INTERNAL`**: Used for backend API calls (token and userinfo endpoints)

This separation allows JupyterHub to communicate with Keycloak via Docker network while users' browsers access Keycloak via public URL.

### Troubleshooting

- Verify the callback URL matches exactly between JupyterHub config and Keycloak client settings
- Check that the client secret is correctly copied from Keycloak
- Ensure the Keycloak groups mapper is configured and users are assigned to groups
- Review JupyterHub logs: `make logs` or `docker logs cogstack-jupyter-hub-dev`
- Set `JUPYTERHUB_LOG_LEVEL="DEBUG"` in jupyter-hub.env for detailed authentication logs

## Enabling GPU support

Pre-requisites (for Linux and Windows): - for Linux, you need to install the nvidia-docker2 package / nvidia toolkit package that adds gpu spport for docker, official documentation here - this also needs to be done for Windows machines, please read the the documentation for WSL2 [here](https://docs.nvidia.com/cuda/wsl-user-guide/index.html).

In [jupyter-hub.env](env/jupyter-hub.env), enable `JUPYTERHUB_DOCKER_ENABLE_GPU_SUPPORT` and set `JUPYTER_HUB_SINGLEUSER_DOCKER_NOTEBOOK_IMAGE` to `cogstacksystems/jupyter-singleuser-gpu:latest`. Run `make -C apps/jupyter-hub/docker start` from the repository root.

## Hub resources

Set `JUPYTER_HUB_CPU_MIN`, `JUPYTER_HUB_CPU_MAX` and `JUPYTER_HUB_RAM` in
[jupyter-hub.env](env/jupyter-hub.env) for the Hub container in Compose and Helm/K3s.
For Helm, run `make -C deployment helm-values jupyter-hub` after changing them.

## User resource limits

Helm uses `jupyterhub.singleuser.cpu` and `jupyterhub.singleuser.memory` for notebook pods.
For DockerSpawner, configure notebook limits in [jupyter-hub.env](env/jupyter-hub.env).

    *   General user resource cap per container, default 2 cores, 2GB ram:
        - `JUPYTER_HUB_SINGLEUSER_RESOURCE_ALLOCATION_USER_CPU_LIMIT`="2"
        - `JUPYTER_HUB_SINGLEUSER_RESOURCE_ALLOCATION_USER_RAM_LIMIT`="2.0G"

    *   Admin resource cap per container, default 2 cores, 4 GB RAM:
        - `JUPYTER_HUB_SINGLEUSER_RESOURCE_ALLOCATION_ADMIN_CPU_LIMIT`="2"
        - `JUPYTER_HUB_SINGLEUSER_RESOURCE_ALLOCATION_ADMIN_RAM_LIMIT`="4.0G"

## Sharing storage between users

It is possible to configure a `scratch` folder/partition that is just a volume that will be shared by multiple users belonging to the same group.
This feature is currently experimental, it requires admins to add users to the same group and then define a folder to be shared (difficult as it is mainly done via config file at present) .

## DEVELOPING

The dev Compose overlay sets `JUPYTER_HUB_DOCKER_CONTAINER_NAME=cogstack-jupyter-hub-dev`.
Keep this value consistent with the Hub container name when customizing the dev stack.
