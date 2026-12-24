---
name: add-to-release-please
description: >-
  Register apps, libraries and Helm charts with release-please in CogStack.
  Use when adding or updating a release path in release-please-config.json
  or .release-please-manifest.json, aligning publish workflows with release
  tags, automating deployment image updates after publication, troubleshooting
  Release Please runs, or keeping uv.lock in sync with release version bumps.
---

# Add to release-please

## 1. Identify the package

- Use the existing repository-relative directory as the key in both [release-please-config.json](../../../release-please-config.json) and [.release-please-manifest.json](../../../.release-please-manifest.json).
- Check both files for an existing entry before adding one.
- Treat an app and its Helm chart as separate packages. Register only the requested paths.
- Use the package's `component` to form tags as `<component>-v<version>`.

| Package key | Component | Example tag |
| --- | --- | --- |
| `apps/ocr-service` | `ocr-service` | `ocr-service-v1.2.0` |
| `deployment/charts/ocr-service` | `helm-charts/ocr-service` | `helm-charts/ocr-service-v0.4.0` |

## 2. Configure the release

Add or update the entry under `packages` in `release-please-config.json`. Match the file's four-space indentation.

| Package layout | `release-type` | Version to update |
| --- | --- | --- |
| `pyproject.toml` at the package root | `python` | `project.version` |
| `package.json` at the package root | `node` | `version` |
| Helm chart with `Chart.yaml` | `helm` | Chart `version` |
| No single root version file, including a nested API and frontend | `simple` | Changelog by default. Use `extra-files` for nested versions. |

Use the existing `apps/cohorter` entry as a base for new packages. Set the key, `release-type` and `component` for the target package. Release-please creates `CHANGELOG.md` on the first release.

```json
{
    "apps/cohorter": {
        "release-type": "simple",
        "component": "cohorter",
        "changelog-path": "CHANGELOG.md",
        "bump-minor-pre-major": false,
        "bump-patch-for-minor-pre-major": false,
        "draft": false,
        "prerelease": false
    }
}
```

### Helm charts

- Use `deployment/charts/<service>` as the package key.
- For a new chart, match the `name` in `Chart.yaml` to the service directory, as in the [OCR chart](../../../deployment/charts/ocr-service/Chart.yaml). Do not append `-helm`.
- Set `component` to `helm-charts/<Chart.yaml name>`. Preserve existing suffixes. For example, `deployment/charts/cohorter` releases as `helm-charts/cohorter-helm`.
- Copy `changelog-sections` from the `deployment/charts/nginx` entry. Keep `feat`, `fix`, `build`, `refactor` and `revert` in that order.
- Omit `extra-files`.

### Nested versions

For a `simple` package with multiple version files, add the relevant entries to `extra-files`. Resolve each path relative to the package directory.

```json
{
    "extra-files": [
        {
            "type": "toml",
            "path": "api/pyproject.toml",
            "jsonpath": "$.project.version"
        },
        {
            "type": "json",
            "path": "frontend/package.json",
            "jsonpath": "$.version"
        }
    ]
}
```

### Python projects with `uv.lock`

A Python release bumps `pyproject.toml`. A stale local project version in `uv.lock` can break `uv sync --locked` and Docker builds that enforce the lockfile.

1. Read `[project].name` from `pyproject.toml`.
2. Locate the matching local project in `uv.lock`.
3. Create or update the following entry in `extra-files`, replacing `<project-name>` with that name. For [JupyterHub](../../../apps/jupyter-hub/pyproject.toml), use `cogstack-jupyter-hub`.

```json
{
    "type": "toml",
    "path": "uv.lock",
    "jsonpath": "$.package[?(@.name.value=='<project-name>')].version"
}
```

Keep `@.name.value` in the filter. The TOML parser wraps scalar values, so `@.name` alone matches nothing. See [release-please#2561](https://github.com/googleapis/release-please/issues/2561).

## 3. Record the last released version

1. Check local tags and the publishing remote. Replace `origin` below if it points to a fork.
2. If a package or chart was renamed, also check the previous component's tags. A new prefix alone does not indicate a first release.
3. Compare the highest released semantic version with the manifest, changelog and any user-supplied version.

```bash
git tag -l '<component>-v*' --sort=version:refname
git ls-remote --tags --refs origin 'refs/tags/<component>-v*'
```

Missing local tags or a version in `Chart.yaml` alone cannot establish release history.

| Evidence | Action |
| --- | --- |
| Verified prior release | Record only the version in `.release-please-manifest.json`, for example `0.3.0` for `helm-charts/nginx-v0.3.0`. |
| Confirmed first release | Set the manifest entry to `0.0.0`. Set `initial-version` in the package config to the intended first version, for example `0.1.0`. |
| History unavailable or conflicting | Preserve any existing manifest version. Flag the uncertainty and leave an unknown version unset. |

## 4. Check publish workflows

**Docker images** — For [multi-architecture builds](../../../.github/workflows/docker_build_multiarch.yml), check `on.push.tags` and `manifest-tags` in the app's caller. `arch-only-tags` adds tags only to individual architectures. Check the release component separately from the image name, e.g. `cogstack-jupyter-hub-v1.2.3` publishes `jupyter-hub`.

**Standard Helm charts** — [build_helm_charts.yml](../../../.github/workflows/build_helm_charts.yml) discovers `deployment/charts/*/Chart.yaml` and matches `helm-charts/*-v*.*.*`. Leave `release_packages.yml` unchanged and skip creating a new workflow.

**Other packages** — Search for the old and new tag prefixes across workflows. An old prefix might use a slash, as in `cogstack-cohorter/v*`.

```bash
rg -n -F -e '<old-prefix>' -e '<component>-v' .github/workflows/
```

If a workflow still uses the old prefix, update the affected parts.

- Match `<component>-v` in `on.push.tags` and any release filters. Preserve the existing version pattern, for example `ocr-service-v*.*.*`.
- Extract the version after `<component>-v` in shell commands and Docker metadata patterns.
- Attach any artifacts to the GitHub release created by release-please. Avoid creating a separate draft release.

### Update deployment image versions

Keep deployment image versions out of `extra-files` because the release PR merges before Docker publishes the images. To enable automatic updates for a service, follow the [NiFi workflow](../../../.github/workflows/docker_build_nifi.yml).

1. In the app's Docker workflow, call [update_image_version.yml](../../../.github/workflows/update_image_version.yml) on release tag pushes after all jobs publishing the required images succeed. Pass the app directory name and the CI app secrets.
2. Add the app to the workflow's `workflow_dispatch` choices. In [update_image_version.sh](../../../.github/scripts/update_image_version.sh), list every image that shares the service's release version.
3. For a Git tag `<component>-vX.Y.Z`, verify that the updater pulls and inspects each `<image>:X.Y.Z` on both `linux/amd64` and `linux/arm64`. A failed check must leave the pins unchanged and prevent the update PR.

## Verify the registration

- [ ] Both JSON files parse and use the same package key.
- [ ] The manifest reflects a verified release or confirmed first-release settings.
- [ ] For Helm, the package key matches the chart directory and the component matches `helm-charts/<Chart.yaml name>`.
- [ ] Helm changelog sections match the other charts.
- [ ] For Python with `uv.lock`, the `extra-files` filter targets the local project's version.
- [ ] For each publish workflow, test a sample tag against its trigger and verify the extracted version.
- [ ] For Helm, verify the sample tag selects exactly one `Chart.yaml` by name.

## Troubleshoot Release Please

- **No release PR** — [release_packages.yml](../../../.github/workflows/release_packages.yml) runs on pushes to upstream `main`. Registration alone may produce no PR. Check for a [releasable commit](https://github.com/googleapis/release-please#step-1-ensure-releasable-units-are-merged) such as `feat` or `fix` affecting the package since its last release.
- **Permission error** — Identify the failed operation in the log. Release Please uses the CogStack CI installation token. Keep `permissions: {}` for `GITHUB_TOKEN`. Check the app's Contents and Pull requests write access.
- **Release creation denied** — If the target commit adds or modifies files under `.github/workflows/` relative to `main`, [GitHub requires Workflows write access](https://docs.github.com/en/rest/releases/releases#create-a-release). Check for [pending installation approval](https://docs.github.com/en/apps/maintaining-github-apps/modifying-a-github-app-registration#changing-the-permissions-of-a-github-app) with the organization owner. Reruns can open PRs and trigger publishing.
