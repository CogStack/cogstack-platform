---
name: cogstack-deployment-standards
description: >-
  Write, organise or review CogStack service .env files. Use when adding
  deployment variables, documenting defaults or checking which settings
  apply to Docker Compose, Helm/K3s or custom deployments.
---

# CogStack deployment standards

## Service environment files

Keep shared defaults in the app's `apps/<service>/env/<service>.env`. Keep credentials and encryption keys in private deployment settings. See [file locations and symlinks](../navigate-cogstack-platform/SKILL.md#service-environment-files) for variants and deployment links.

### Classify settings by use

Trace each variable through the Compose files and overlays, Make targets, startup scripts, Helm values and templates that consume it. Check the rendered configuration. Loading a file for Compose interpolation does not automatically pass every variable into the container.

For new project settings, use `<SERVICE>_<SETTING>` for shared values. Reserve `_DOCKER_` and `_K3S_` for settings specific to one deployment method. Keep names required by upstream software.

Use `<SERVICE>_CPU_MIN`, `<SERVICE>_CPU_MAX` and `<SERVICE>_RAM` for resource settings. Use `_RAM_MIN` and `_RAM_MAX` for separate memory requests and limits. Group each setting by actual use. For example, both deployment paths use `OPENSEARCH_RAM`, while only Helm uses `OPENSEARCH_CPU_MIN` and `OPENSEARCH_CPU_MAX`.

### Organise the file

Start with the service name and a short guide to the sections a new user needs. Use numbered comment headings in this order, skipping empty sections.

1. **Shared by Docker Compose and Helm/K3s** — Define common settings once. Explain differences in how each deployment uses them.
2. **Docker Compose only** — Group image, host port and other Compose settings. Label any values that need a custom overlay.
3. **Helm/K3s only** — Group replica count, node placement, storage and other chart settings. Mention any dependent charts that need re-rendering.
4. **Advanced settings for custom deployments** — Identify settings that require custom configuration or scripts to take effect.
5. **Optional integrations** — Group settings by feature and explain any separate setup.

Put common choices first. Use short comments for units, examples and non-obvious defaults. See [OpenSearch](../../../apps/opensearch/env/opensearch.env) for the full layout and [OpenSearch Dashboards](../../../apps/opensearch-dashboards/env/opensearch-dashboards.env) for a shorter example.

### Verify changes

For a reorganisation, preserve names, defaults, quoting and shell overrides. Define variables before other assignments that expand them. Check for custom consumers before treating an unreferenced setting as obsolete.

Compare affected Compose modes and Helm manifests before and after using the same inputs. Run `make -C apps/<service>/docker check-config` where available. Render Helm values in a temporary copy if needed to protect local `values.yaml` edits. For intentional setting changes, verify the expected difference in the rendered service or pod.
