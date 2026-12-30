---
name: navigate-cogstack-platform
description: >-
  Locate and change CogStack Platform apps, Docker Compose stacks, GitHub Actions,
  Helm charts, deployment configuration, and documentation. Use when deciding where a file
  or setting belongs, scaffolding a new app, or tracing a change across app
  packaging and Kubernetes.
---

# Navigate CogStack Platform

Use repository-relative paths. Run commands from the repository root unless a step specifies another directory.

| Work | Start here |
| --- | --- |
| App code, image builds or Compose | `apps/<service>/README.md` and the app directory |
| Shared Compose commands | [apps/make/docker.mk](../../../apps/make/docker.mk) |
| Writing or reviewing service `.env` files | [cogstack-deployment-standards](../cogstack-deployment-standards/SKILL.md) |
| Kubernetes resources or Helm values | `deployment/charts/<service>/` |
| Community Edition (CE) dependencies and overrides | `deployment/charts/ce/` |
| Cluster setup, shared settings or certificates | [Deployment layout](#deployment-layout) |
| Published documentation | `docs/docs/`, `docs/mkdocs.yml` and the [docs guide](../../../docs/README.md) |
| Build, smoke test and release workflows | [GitHub Actions](#github-actions) |
| Registering a package or troubleshooting Release Please | [add-to-release-please](../add-to-release-please/SKILL.md) |

## Create an app

- For a runnable app, explain how to configure, run and verify it in `apps/<service>/README.md`.
- For a demo, image or config directory used by another component, document where it is used in its README.
- Use the layout below only for a new standalone Compose stack.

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

### Configure Compose

- Put shared definitions in `docker-compose.base.yml`.
- Include the base file from `docker-compose.yml`.
- Add overlays only for supported modes.
- Track only non-secret defaults in `env/<service>.env` and its variants. [Link each file into deployment](#service-environment-files).
- For an NGINX proxy, extend the shared service in [apps/nginx/docker/docker-compose.proxy.yml](../../../apps/nginx/docker/docker-compose.proxy.yml). Select the profile in the app and keep image names and build settings in `apps/nginx/`.

Use the same env file order in the Compose include and Make.

1. Load `deployment/env/general.env`, respecting `COGSTACK_GENERAL_ENV_FILE`.
2. Load only the required authentication or certificate files. Follow [one variable per setting](../cogstack-deployment-standards/SKILL.md#one-variable-per-setting). For authentication, respect `COGSTACK_AUTH_ENV_FILE` in the Compose include. In Make use `EXTRA_ENV_FILES = --env-file "$(AUTH_ENV_FILE)"` or `DEV_ENV_FILES` for development only. Use `=` so Make resolves `AUTH_ENV_FILE` after including `docker.mk`.
3. Load the app's `env/<service>.env` last. Use exported shell variables for local overrides.

### Configure `docker/Makefile`

- [ ] Set `APP_NAME`.
- [ ] Set `COMPOSE_ENV_FILE := ../env/<service>.env`.
- [ ] Match `COMPOSE_MODES` to the overlays in the table below.
- [ ] List app-specific recipes in `EXTRA_TARGETS` for `help` and `.PHONY`. Include `start-dev-build` if the dev overlay builds local images.
- [ ] For `show-env`, list only non-secret variable names in `SHOW_ENV_VARS`.
- [ ] When default and production share a project and development has its own, add `stop-all` to `EXTRA_TARGETS` if needed. For cleanup, set `CLEANUP_COMMANDS` to `delete` (containers), `down` (containers and managed networks) or both. Use `DELETE_SERVICES` to limit `delete-*` to specific services.
- [ ] Place `include ../../make/docker.mk` after these variables.

| Overlays | Makefile setting |
| --- | --- |
| None, as in [NGINX](../../../apps/nginx/docker/Makefile) | Omit `COMPOSE_MODES` |
| Development only | `COMPOSE_MODES := dev` |
| Production only | `COMPOSE_MODES := prod` |
| Both, as in [PostgreSQL](../../../apps/pgsql/docker/Makefile) | `COMPOSE_MODES := dev prod` |

## Modify an existing app

- Follow the app's existing entry points. Cohorter and Observability have separate setups. [OpenBao](../../../apps/openbao/docker/Makefile) uses the default stack for development and keeps its dev aliases.
- For MedCAT Trainer, the [Docker Make targets](../../../apps/medcat-trainer/docker/Makefile) (`start`, `start-prod`) and [Helm installer](../../../deployment/scripts/utils/helm_install.sh) provision its database and login on the running shared `pgsql` instance. Direct `docker compose up` and `helm install` skip provisioning. The installer gives `MEDCAT_TRAINER_DB_HOST`, `MEDCAT_TRAINER_DB_PORT` and `MEDCAT_TRAINER_DB_NAME` precedence over `HELM_VALUES`.
- Before moving files, check symlinks in `deployment/env/` and `deployment/charts/`. Helm uses `apps/pgsql/docker/init` and OpenSearch config and security files.

When refactoring a Compose stack, work from the app's Compose directory.

1. Capture `docker compose config` before editing.
2. Render the configuration again with the same env files and overlays.
3. Compare project and volume names, network ownership (external or Compose-managed) and service-specific commands. Preserve them unless the change requires otherwise.

## GitHub Actions

### Docker builds

- Follow [NGINX](../../../.github/workflows/docker_build_nginx.yml). Keep app triggers and tag rules in the caller. Include [docker_build_multiarch.yml](../../../.github/workflows/docker_build_multiarch.yml) in its path filters and reuse it for native builds and publishing.
- Where a smoke test exists, run it as a job and set `needs: smoke` on every build that can push. The shared `build` job can push before `manifest` runs. Cohorter currently has no smoke test.
- [JupyterHub](../../../.github/workflows/docker_build_jupyterhub.yml) groups both CPU images so both architectures finish before either manifest publishes. Its separate AMD64 GPU build depends on the same smoke test.
- Keep checks and publishing in separate concurrency groups. Cancel only superseded PR runs. Build manifests from the current run's digests.
- Use `contents: read` by default. [Cohorter](../../../.github/workflows/docker_build_cohorter.yml) also needs `packages: read` for private npm dependencies via a BuildKit secret. Gate Docker Hub login and pushes on `PUBLISH`.

### Docker smoke tests

- Expose shared smoke tests through `workflow_call`. Keep direct PR and main triggers for inputs the build caller misses, such as `apps/make/docker.mk`, env files, proxy profiles, certificate scripts and test helpers.
- Test the checkout with `make -C apps/<service>/docker start-dev-build` where available. Keep prebuilt image checks separate, as in [OCR](../../../.github/workflows/docker_smoke_ocr_service.yml).
- Source the app's `.env` and use its variable names directly (`$$VAR` in Make recipes). Keep port and resource defaults there. Compose fallbacks are fine.
- Reuse `health-check` where available. Pass retries and timeouts via `HEALTH_FLAGS`. For TLS, verify against the CA from [setup-docker-smoke-certs](../../../.github/actions/setup-docker-smoke-certs/action.yml).
- Check a real operation. [JupyterHub](../../../.github/workflows/docker_smoke_jupyterhub.yml) uses `authentication.env` to log in and verify `/hub/api/user`. OCR processes a sample without credentials. Collect logs on failure and always tear down the stack.

### Helm

- In [build_helm_charts.yml](../../../.github/workflows/build_helm_charts.yml), add chart inputs outside `deployment/charts/` to both the shared `paths` filter and `extra_inputs`. For example, changes to `apps/pgsql/docker/init/` must select the PostgreSQL chart.
- Only release tags publish. `helm-publish` waits for `helm-lint-test`. Some charts install with zero replicas in CI, and the separate runtime smoke workflows do not block publishing.
- For Helm smoke tests, reuse [setup-helm-smoke](../../../.github/actions/setup-helm-smoke/action.yml) and the [diagnostics helper](../../../.github/scripts/helper_smoke_helm_diagnostics.sh). When moving a helper, check callers and path filters.

## Deployment layout

Run `make -C deployment help` for available commands. See the [deployment README](../../../deployment/README.md) for installation and configuration and the [script guide](../../../deployment/scripts/README.md) for implementation details.

| Path under `deployment/` | Purpose |
| --- | --- |
| `env/` | Namespace and shared defaults in `general.env`, authentication, certificates and service settings |
| `infrastructure/k3s/` | Server settings in `config.yaml` and local storage candidates in `storage.yaml` |
| `make/setup.mk`, `make/certs.mk` | Cluster setup and certificate commands |
| `make/k3s-config.mk` | Secrets and ConfigMaps |
| `make/charts.mk`, `make/arguments.mk` | Helm commands, positional arguments and defaults |
| `scripts/installation_utils/` | Host tool installation and verification, K3s and storage setup |
| `scripts/security/` | Certificate generation and authentication Secrets |
| `scripts/utils/`, `scripts/maintenance/` | Helm helpers and dependency audits, respectively |
| `security/templates/` | Tracked OpenSSL profile |
| `security/certificates/` | Git-ignored certificates and private keys by default. `SECURITY_DIR` changes the security root. |

- For new deployment recipes, add the recipe file to `recipe_files` in [deployment/Makefile](../../../deployment/Makefile) so Make loads it and lists its commands in help.

### Service environment files

- Keep the original files in `apps/<service>/env/<service>*.env`. Edit service settings there.
- For **every tracked file** matching that pattern, commit a **relative symlink** with the same filename in `deployment/env/`. Never copy the contents into a second file.
- Include variants such as `deployment/env/ocr-service-text-only.env` → `../../apps/ocr-service/env/ocr-service-text-only.env`.
- When adding, renaming or removing a file, update its symlink and the matching exception in [deployment/.gitignore](../../../deployment/.gitignore) together.
- Shared platform files such as `general.env`, `authentication.env` and `certificates.env` stay in `deployment/env/`.

## Change Helm configuration

**Community Edition (CE) is on hold pending a broader revision.** Leave `deployment/charts/ce/` unchanged, including generated files and dependency updates, until the user explicitly requests work on that chart.

- **New service chart** — Under `deployment/charts/<service>/`, use `name: <service>` in `Chart.yaml` without adding a `-helm` suffix. See the [OCR chart](../../../deployment/charts/ocr-service/Chart.yaml).
- **Chart rename** — Check references in CE dependencies, `Chart.lock` and `release-please-config.json`. The release component follows `helm-charts/<Chart.yaml name>`. Some existing names end in `-helm`.
- **Service resources** — Check the chart's `templates/` and any `values.yaml`.
- **CE dependency or override** — Check aliases and sources in the [umbrella chart](../../../deployment/charts/ce/Chart.yaml) and [CE values](../../../deployment/charts/ce/values.yaml). Follow the dependency for implementation changes.
- **Generated values** — If `values.env.yaml` exists, trace its inputs through the [values renderer](../../../deployment/scripts/utils/render_helm_values.sh). Edit the template or source settings.
- **New chart** — `make install` and `make uninstall` discover `deployment/charts/*/Chart.yaml` automatically. Add `values.env.yaml` beside `Chart.yaml` to include the chart in `make helm-values`.
- **Chart documentation** — Edit `README.md.gotmpl` when present. The pre-commit hook regenerates that chart's README. Otherwise edit `README.md` directly.

`make -C deployment helm-values <service>` **overwrites `values.yaml`**. Preserve any local edits before rendering.

### Trace a PostgreSQL image change

1. Find `POSTGRES_DOCKER_IMAGE` in `apps/pgsql/env/pgsql.env`. Compose reads it directly and Helm reads it through `deployment/env/pgsql.env`.
2. Check the image variable in [values.env.yaml](../../../deployment/charts/pgsql/values.env.yaml) and run `make -C deployment helm-values pgsql`.
3. Run `helm template pgsql deployment/charts/pgsql` and verify the image in the rendered [StatefulSet](../../../deployment/charts/pgsql/templates/statefulset.yaml).

## Verify the change

Run the checks that apply to the files you changed.

- [ ] **Workflows** — Run `actionlint` from the repository root. For Docker, verify PRs and default manual runs never publish. Only upstream pushes to `main` or matching release tags (excluding deletions) and explicit manual publishes on `main` may push images. Check that a failed smoke test skips every dependent build.
- [ ] **Service env files** — Verify each `deployment/env/<filename>` is a symlink to the original app file with `readlink deployment/env/<filename>` and check the target exists.
- [ ] **New stack** — Check that Git allows the app defaults with `git check-ignore -v --no-index apps/<service>/env/<service>.env`. See [PostgreSQL's ignore rules](../../../apps/pgsql/.gitignore).
- [ ] **New stack** — Check that `make -C apps/<service>/docker help` lists the supported commands.
- [ ] **Compose validation** — Run `make -C apps/<service>/docker check-config` for each affected app. [Compose CI](../../../.github/workflows/docker_check_config.yml) discovers `apps/*/docker/Makefile` automatically, excluding Cohorter and Observability.
- [ ] **Shared Compose inputs** — If `apps/make/docker.mk` or `deployment/env/general.env` changed, run `check-config` for every app in the Docker config workflow.
- [ ] **Helm chart** — Follow the [chart guide](../../../deployment/charts/README.md) to lint and template each affected chart.
