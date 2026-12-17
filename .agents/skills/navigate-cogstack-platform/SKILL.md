---
name: navigate-cogstack-platform
description: >-
  Locate and change CogStack Platform apps, Docker Compose stacks, Helm charts,
  deployment configuration, and documentation. Use when deciding where a file
  or setting belongs, scaffolding a new app, or tracing a change across app
  packaging and Kubernetes.
---

# Navigate CogStack Platform

Use repository-relative paths when locating the files for a change.

| Work | Start here |
| --- | --- |
| App code, image builds, or Docker Compose | `apps/<service>/` and its README. |
| Shared Docker Compose commands | [apps/make/docker.mk](../../../apps/make/docker.mk). |
| A service's Kubernetes resources or Helm values | `deployment/charts/<service>/`. |
| Community Edition (CE) dependencies or values overrides | `deployment/charts/ce/`, the umbrella chart. |
| Shared deployment settings, cluster setup, or certificates | `deployment/Makefile` and the [deployment layout](#deployment-layout) below. |
| Published documentation | `docs/docs/` and `docs/mkdocs.yml`. |
| Build, smoke test, and release workflows | `.github/workflows/`. |

See the [docs guide](../../../docs/README.md) for the documentation site's commands.

## App layout

Give each app a root `README.md` that explains how to configure, run, and verify it, or how it is used by another component. Let the rest of the app directory follow the codebase's needs.

Use this layout for new standalone Docker Compose apps. Follow the existing app's entry points when changing an established app.

```text
apps/<service>/
├── README.md
├── docker/
│   ├── Makefile
│   ├── docker-compose.yml
│   ├── docker-compose.base.yml
│   ├── docker-compose.dev.yml   (optional)
│   └── docker-compose.prod.yml  (optional)
└── env/
    └── <service>.env
```

- Put shared services in `docker-compose.base.yml`. Include it from `docker-compose.yml` and add overlays only for supported modes.
- Keep the Compose include and Makefile aligned. Load shared defaults from `deployment/env/general.env` first, then any required auth or certificate files, then the app's `env/<service>.env`. Preserve `COGSTACK_GENERAL_ENV_FILE` overrides. The shared Makefile loads an optional `docker/.env` last.
- In `docker/Makefile`, set `APP_NAME`, `COMPOSE_ENV_FILE` and the supported `COMPOSE_MODES` (`dev`, `prod`, or both) before `include ../../make/docker.mk`. Omit `COMPOSE_MODES` for a default-only stack. Keep service-specific recipes local and list them in `EXTRA_TARGETS` for help and `.PHONY`.
- For demos, image-only components, and config-only directories, document where they are used. Add a Compose layout when the component provides a standalone stack.

See the [NGINX Makefile](../../../apps/nginx/docker/Makefile) for a default-only stack and [PostgreSQL](../../../apps/pgsql/docker/Makefile) for both overlays. The [Docker config workflow](../../../.github/workflows/docker_check_config.yml) lists participating apps explicitly. Cohorter, Observability and OpenBao have separate setups.

## Deployment layout

Run `make -C deployment help` to see the entry points in [deployment/Makefile](../../../deployment/Makefile). Register new deployment recipe files in `recipe_files` so Make loads them and includes their commands in help. The [deployment README](../../../deployment/README.md) explains the install and configuration workflows.

| Path under `deployment/` | What belongs there |
| --- | --- |
| `charts/` | Helm chart sources. Use `charts/<service>/` for a service's templates and values. Use `charts/ce/` for CE dependencies and umbrella-level overrides. |
| `env/` | Inputs read by deployment commands, including namespace and shared defaults in `general.env`, authentication and certificate settings, and service-specific settings. Many service files are symlinks to `apps/<service>/env/`. Follow the link to find the source file. |
| `infrastructure/` | Host and cluster configuration. `infrastructure/k3s/config.yaml` holds K3s server settings and `infrastructure/k3s/storage.yaml` defines local storage candidates. |
| `make/` | Recipes included by `Makefile`. `setup.mk` handles cluster setup, `certs.mk` handles certificate targets, `k3s-config.mk` prepares and applies Secrets and ConfigMaps, `charts.mk` renders values and manages Helm releases, and `arguments.mk` defines positional arguments and defaults. |
| `scripts/` | Deployment implementation. `installation_utils/` installs and verifies host tools and sets up K3s and storage. `security/` generates and loads certificates and authentication Secrets. `utils/` contains Helm installation, values rendering, and related helpers. `maintenance/` contains dependency audit tooling. See the [script guide](../../../deployment/scripts/README.md). |
| `security/` | TLS inputs and local output. `security/templates/` contains the tracked OpenSSL profile. `security/certificates/` is the default output area for generated certificates and private keys, which Git ignores. `SECURITY_DIR` selects another location. |

## Helm and verification

- Inspect the service chart's `Chart.yaml`, `templates/`, and `values.yaml` as applicable. For charts with `values.env.yaml`, trace inputs through the [values renderer](../../../deployment/scripts/utils/render_helm_values.sh). `make -C deployment helm-values <service>` overwrites `values.yaml`. Chart installation discovers directories automatically, while rendering uses `helm_values_charts` in [arguments.mk](../../../deployment/make/arguments.mk).
- For CE defaults or dependency changes, read [the umbrella Chart.yaml](../../../deployment/charts/ce/Chart.yaml) and [its values](../../../deployment/charts/ce/values.yaml). Check aliases and dependency sources there, then follow the dependency for service implementation changes.
- Run `make -C apps/<service>/docker check-config` for each affected stack using the shared Makefile. Check all apps in the Docker config workflow when changing `apps/make/docker.mk`.
- Check symlinks before moving app files. Helm also reads `apps/pgsql/docker/init` and OpenSearch config and security files. For affected charts, follow the lint and template checks in the [chart guide](../../../deployment/charts/README.md).
- When registering an app or chart for releases, use [add-to-release-please](../add-to-release-please/SKILL.md).
