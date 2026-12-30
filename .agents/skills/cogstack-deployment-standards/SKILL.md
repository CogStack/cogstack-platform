---
name: cogstack-deployment-standards
description: >-
  Write or review CogStack environment variables across Docker Compose,
  Helm/K3s, bootstrap scripts and CI. Use for service .env files, authentication
  settings, shared defaults and overrides.
---

# CogStack deployment standards

## Service environment files

### One variable per setting

Before adding a variable, check the existing env files and consumers for the same setting. Reuse its name across development, production, Compose, Helm, bootstrap and CI. Change the value through an override. Avoid per-mode copies and legacy aliases. Map a name required by an upstream image at the container boundary.

- Keep service defaults in `apps/<service>/env/<service>.env`. Reserve `deployment/env/general.env` for shared non-secret platform settings. See [file locations and symlinks](../navigate-cogstack-platform/SKILL.md#service-environment-files).
- Define login variables in `deployment/env/authentication.env`. Use `COGSTACK_AUTH_ENV_FILE` as the single project-wide override for a private file, with an absolute path. Pass only the credentials each service needs. Keep real secrets out of tracked files.
- Define a default once with `NAME=${NAME:-default}` when an empty value should select it. Use bare `${NAME:?}` for required inputs in shell and Compose. Keep `${NAME}` in `envsubst` templates.

### Align Docker Compose and Helm/K3s

Trace each setting through Make, the Compose files and overlays, Helm values and templates, and the startup scripts that consume it. Loading a file for Compose interpolation does not automatically pass every variable into the container.

When both platforms run the same workload, use the service env file for the shared image release, internal ports, runtime options and resource defaults. Reference those settings in Compose and the chart's `values.env.yaml` where present. Regenerate `values.yaml` from the template. Preserve intentional differences such as local image builds, host port mappings and Kubernetes autoscaling.

For new project settings, use `<SERVICE>_<SETTING>` for shared values. Reserve `_DOCKER_` and `_K3S_` for settings specific to one deployment method.

Keep independent stacks runnable on their own. Before adding a dependency on another service's env file, check whether an existing endpoint setting or exported override suffices. Keep service defaults in the app. Extend the shared renderer only for behaviour the existing configuration cannot express.

### Published image versions

For services that deploy versioned images built in this repository, define `<SERVICE>_IMAGE_RELEASE_VERSION` once in the service `.env`. Reference it in the Compose image names and Helm `values.env.yaml` tags that share the release. Preserve existing shell overrides.

Use the [post-publication workflow](../add-to-release-please/SKILL.md#update-deployment-image-versions) to advance both platforms to the same verified release. If publication or verification fails for any required image or architecture, keep the previous version in both Compose and Helm.

### CPU and memory

Apply these mappings per container. Document which containers receive each allowance, especially when a service runs several workloads. Express CPU in cores, such as `0.25`.

| Variable suffix | Docker Compose | Kubernetes |
| --- | --- | --- |
| `_CPU_MIN` | CPU reservation | CPU request |
| `_CPU_MAX` | CPU limit | CPU limit |
| `_RAM` | Memory limit and reservation if equal | Memory limit and request if equal |
| `_RAM_MIN` | Memory reservation | Memory request |
| `_RAM_MAX` | Memory limit | Memory limit |

Use `_RAM_MIN` and `_RAM_MAX` for independently configurable requests and limits. Use lowercase size units in shared defaults. The [Helm renderer](../../../deployment/scripts/utils/render_helm_values.sh) converts `512m` to `512Mi` and `1g` to `1Gi` for names ending in `_RAM`, `_RAM_MIN`, `_RAM_MAX` or `_TMPFS_SIZE`. The last suffix controls temporary storage size.

### Organise the file

Start with the service name and a short guide to the sections a new user needs. Use numbered comment headings in this order, skipping empty sections.

1. **Shared by Docker Compose and Helm/K3s** — Define common settings once. Explain differences in how each deployment uses them.
2. **Docker Compose only** — Group local build options, published host ports and other Compose settings. Label any values that need a custom overlay.
3. **Helm/K3s only** — Group replicas, autoscaling, node placement and chart-specific storage settings. Mention any dependent charts that need re-rendering.
4. **Advanced settings for custom deployments** — Identify settings that require custom configuration or scripts to take effect.
5. **Optional integrations** — Group settings by feature and explain any separate setup.

Put common choices first. Use short comments for units, examples and non-obvious defaults. See [OpenSearch](../../../apps/opensearch/env/opensearch.env) for the full layout and [OpenSearch Dashboards](../../../apps/opensearch-dashboards/env/opensearch-dashboards.env) for a shorter example.

### Verify changes

For a reorganisation, preserve names, defaults, quoting and shell overrides. Define variables before other assignments that expand them. Check for custom consumers before treating an unreferenced setting as obsolete.

1. For Compose, run `make -C apps/<service>/docker check-config` where available. Inspect `docker compose config` for each affected mode using the same env files and overlays as Make.
2. For Helm, regenerate templated values with `make -C deployment helm-values <service>`. Use a temporary copy to protect local `values.yaml` edits. Run `helm lint` and inspect the workload from `helm template`.
3. For shared settings, compare the rendered image, ports, environment, arguments and equivalent resource quantities across platforms. Test defaults and the same non-default override on both paths. Matching defaults alone can hide a hardcoded value.
4. For authentication changes, test one private file with dummy values across all affected modes, including bootstrap and Secret creation. Check that missing required inputs fail and unrelated credentials stay out of containers. Avoid printing secrets.
5. Check that only the intended settings and containers changed. When changing shared rendering logic, compare affected charts before and after with the same inputs.
