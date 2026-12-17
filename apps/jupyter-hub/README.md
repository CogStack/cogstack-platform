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

ENV variables are located in: [env/jupyter.env](./env/jupyter.env) and the repository-wide [deployment/env/general.env](../../deployment/env/general.env).\
Please check the ENV file for additional information, every variable is commented and described.

## Python packages installed

Top-level Python dependencies are declared in [pyproject.toml](./pyproject.toml). Exact resolved versions are pinned in [uv.lock](./uv.lock).

## Security

### Docker Compose TLS certificates

NGINX handles public HTTPS and forwards requests to JupyterHub on the internal Docker network. Before starting Docker Compose, provision these files under `deployment/security`:

- `certificates/nginx/tls.crt` contains the PEM-encoded server certificate and any intermediate certificates.
- `certificates/nginx/tls.key` contains the matching private key. Restrict its permissions to the account that manages the deployment.

For local access at `https://jupyter.localhost:8888`, include `DNS:jupyter.localhost` in `NGINX_TLS_SANS` when generating the certificate and configure your client to trust its issuer. For other deployments, use the hostname users will visit.

To use a custom certificate bundle, export `SECURITY_DIR` as the absolute path to the parent of `certificates/` before starting the service. Compose mounts both files read-only into NGINX and fails if either is missing.

### Cookie Secret Management

The Docker Compose deployment requires a secure cookie secret file with restrictive permissions.
To keep the repository clean and avoid permission-related issues, the cookie secret file is ignored by Git and generated locally as needed.

### File Location

    ```bash
    config/jupyterhub_cookie_secret
    ```

This file is intentionally listed in `.gitignore`, so it is never tracked or committed.

### Generating a New Cookie Secret

From the repository root:

```bash
make -C apps/jupyter-hub/docker jupyter-generate-cookie-secret
```

This creates or replaces `apps/jupyter-hub/config/jupyterhub_cookie_secret` with a hex-encoded 32-byte secret and owner-only read and write permissions (`0600`). When rotating the secret for a running deployment, recreate the Hub container to pick up the replaced file. Existing login cookies will be invalidated.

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
- **Remove containers:** `make down`, `make down-dev`, or `make down-prod`
- **Load envs:** `make load-env`
- **Show envs:** `make show-env`
- **Show logs:** `make logs`, `make logs-dev` - dev container
- **Health check:** `make health-check`
- **Stop all containers:** `make stop-all` (use `make down-all` to remove them)

Run `make help` from the `docker/` directory for all [Makefile commands](./docker/Makefile).

The default Compose configuration and Makefile load the shared
`deployment/env/general.env` and app-specific `env/jupyter.env`.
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

The [CogStack JupyterHub chart](../../deployment/charts/jupyter-hub) wraps the upstream JupyterHub chart and uses KubeSpawner to start notebooks as Kubernetes pods. The default configuration requires a Kubernetes cluster with a default StorageClass for the Hub and notebook PVCs. It uses a shared demo password with `DummyAuthenticator`. Configure your authentication provider before exposing the Hub to users. In the shared CogStack deployment, Traefik forwards TLS to NGINX, which provides HTTPS at `https://jupyter.cogstack/`.

Run from the repository root with your Helm values file. For `DummyAuthenticator`,
set `jupyterhub.hub.config.DummyAuthenticator.password` in that file.

```bash
helm upgrade --install cogstack-jupyterhub ./deployment/charts/jupyter-hub \
  --namespace cogstack --create-namespace --wait --timeout 10m -f jupyterhub-values.yaml
```

The chart generates the Hub cookie secret in a Kubernetes Secret. Configure Helm deployments with an override file passed via `-f`, using `jupyterhub.hub.config` for authentication and `jupyterhub.singleuser.storage` for notebook PVCs. The shared NGINX chart handles public routing and TLS. See the [chart values](../../deployment/charts/jupyter-hub/values.yaml) and [chart README](../../deployment/charts/jupyter-hub/README.md).

The default proxy Service is internal to the cluster. To access it locally, run:

```bash
kubectl --namespace cogstack port-forward service/proxy-public 8888:80
```

Open `http://localhost:8888`. For the demo configuration, sign in as `admin` using the password from your Helm values file. The `make -C deployment install jupyter-hub` target reads `JUPYTERHUB_DUMMY_AUTH_PASSWORD` from `deployment/env/authentication.env`. Start a notebook server to check that Kubernetes can provision the user’s storage and launch the notebook pod.

### Validate the chart locally

Lint and render the manifests from the repository root before deploying. If you use an override file, pass the same `-f` argument to both checks.

```bash
helm lint ./deployment/charts/jupyter-hub
helm template cogstack-jupyterhub ./deployment/charts/jupyter-hub --namespace cogstack >/dev/null
```

CI chart validation lives in the shared [Helm workflow](../../.github/workflows/build_helm_charts.yml).

## Docker Compose access and account control

Open `https://jupyter.localhost:8888` to access the local Hub through NGINX.

Creating accounts for other users is possible, just go to the admin page `https://jupyter.localhost:8888/hub/admin#/`, click on add users and follow the instructions (make sure usernames are lower-cased and DO NOT contain symbols, if usernames contain uppercase they will be converted to lower case in the creation process).

The default password is blank, you can set the password for the admin user the first time you LOG IN, remember it.

Or you can set the password is defined by a local variable `JUPYTERHUB_PASSWORD` in `.env` file that is the password SHA-1 value if the authenticator is set to either LocalAuthenticator or Native read more in [jupyter doc](https://jupyterhub.readthedocs.io/en/stable/api/auth.html?highlight#) about this.

**Users must use the "/work/"directory for their work, otherwise files might not get saved!**

## Enabling OIDC Authentication

JupyterHub can be configured to authenticate users via OAuth2/OIDC using Keycloak (or other OIDC providers). The implementation uses the `GenericOAuthenticator` from the `oauthenticator` package, which provides flexible OIDC integration.

### Configuration Steps

1. **Enable OIDC Authentication**

   Set the following in [env/jupyter.env](./env/jupyter.env):
   ```bash
   JUPYTERHUB_DOCKER_ENABLE_OIDC_AUTH="true"
   ```

2. **Configure OAuth Client Settings**

   The following environment variables must be configured in [env/jupyter.env](./env/jupyter.env):

   | Variable | Description | Example |
   |----------|-------------|---------|
   | `JUPYTERHUB_OAUTH_CLIENT_ID` | OAuth client ID registered in Keycloak | `cogstack-jupyterhub` |
   | `JUPYTERHUB_OAUTH_CLIENT_SECRET` | OAuth client secret from Keycloak | `your-secure-secret-here` |
   | `JUPYTERHUB_OAUTH_CALLBACK_URL` | OAuth callback URL (must match the public NGINX URL and Keycloak config) | `https://jupyter.localhost:8888/hub/oauth_callback` |
   | `JUPYTERHUB_KEYCLOAK_URL_PUBLIC` | Browser-accessible Keycloak URL | `http://keycloak.cogstack.localhost` |
   | `JUPYTERHUB_KEYCLOAK_URL_INTERNAL` | Internal container-to-container Keycloak URL | `http://keycloak:8080` |
   | `JUPYTERHUB_KEYCLOAK_REALM` | Keycloak realm name | `cogstack-realm` |

   **Security Note:** Change `JUPYTERHUB_OAUTH_CLIENT_SECRET` to a secure value obtained from your Keycloak client configuration. Do not use the example value in production.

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

4. **Groups (Optional but Recommended):**
   - Create groups in Keycloak: `jupyterhub-users` and `jupyterhub-admins`
   - Assign users to appropriate groups for access control

### Authentication Behavior

When OIDC is enabled:
- Users are automatically redirected to Keycloak for authentication (no local login page)
- Only users in the `jupyterhub-users` or `jupyterhub-admins` groups can access JupyterHub (see config/jupyterhub_config.py:318)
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
- Set `JUPYTERHUB_LOG_LEVEL="DEBUG"` in jupyter.env for detailed authentication logs

## Enabling GPU support

Pre-requisites (for Linux and Windows): - for Linux, you need to install the nvidia-docker2 package / nvidia toolkit package that adds gpu spport for docker, official documentation here - this also needs to be done for Windows machines, please read the the documentation for WSL2 [here](https://docs.nvidia.com/cuda/wsl-user-guide/index.html).

In [env/jupyter.env](./env/jupyter.env):

    - change `JUPYTERHUB_DOCKER_ENABLE_GPU_SUPPORT` from `false` to `true`.
    - change `JUPYTERHUB_JUPYTER_HUB_SINGLEUSER_DOCKER_NOTEBOOK_IMAGE` from `cogstacksystems/jupyter-singleuser:latest` to `cogstacksystems/jupyter-singleuser-gpu:latest`.
    - in the main repo folder, execute the following command in terminal: `source env/jupyter.env`, then `docker compose up -d`.

*Use any release version you want instead of `latest` as necessary.

## User resource limits

Users can have their resources limited (currently only CPU + RAM), there is a default `USER` and `ADMIN` role, future work will add more configurable roles.\
Change the corresponding variables in [env/jupyter.env](./env/jupyter.env):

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
