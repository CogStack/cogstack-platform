# OpenSearch Dashboards

This app runs OpenSearch Dashboards against an existing OpenSearch stack.
Follow the [OpenSearch setup guide](../opensearch/README.md) to provision TLS
certificates and set the Dashboards service account password.

Configure [opensearch-dashboards.env](env/opensearch-dashboards.env) and the
shared [general.env](../../deployment/env/general.env). Start OpenSearch first
so the shared Docker network and upstream service are available.

**Upgrading from multi-tenancy?** [Export tenant assets before switching to
Workspaces](#workspaces-and-access).

From the repository root, run the following commands.

```bash
make -C apps/opensearch-dashboards/docker check-config
make -C apps/opensearch-dashboards/docker start
```

The default and production configurations require `KIBANA_PASSWORD`.
Use `make start-dev` for the development configuration, `make logs` to follow
logs and `make stop` to stop the default stack. Run `make help` in the
[docker directory](docker/Makefile) for all commands.

The first Make start generates a private `env/dashboards-cookie.env` file.
Keep it across container recreations to preserve sign-ins. If you run Compose
directly, create it first with `make -C apps/opensearch-dashboards/docker ../env/dashboards-cookie.env`.

Compose and Helm share the pinned image and OpenSearch timeouts in
`opensearch-dashboards.env`. After changing them, run
`make -C deployment helm-values opensearch-dashboards` before upgrading K3s.

## Workspaces and access

Compose and Helm enable the new home page, Workspaces, Explore and saved-object
permissions. Dashboards multi-tenancy is disabled. Both deployments enable the
[Assistant UI](https://docs.opensearch.org/3.10/dashboards/dashboards-assistant/).
Chat and query assistance require configured models and agents in OpenSearch.

1. Before upgrading, export the saved objects you need from each tenant.
   Preserve your saved-object index override if you use one.
2. Upgrade Dashboards only. For an existing Compose deployment, run
   `make -C apps/opensearch-dashboards/docker start UP_FLAGS="--force-recreate --wait"`.
   For k3s, follow the [chart instructions](../../deployment/charts/opensearch-dashboards/README.md).
3. Sign in as `admin`. Use [Migrate existing assets](https://docs.opensearch.org/3.10/dashboards/workspace/manage-workspace/)
   for unassigned assets, or create a workspace and import the relevant tenant
   export. Keep assets with different audiences in separate workspaces.
4. Grant [workspace access](https://docs.opensearch.org/3.10/dashboards/workspace/workspace-acl/)
   explicitly. For example, add `cogstack_user` as a viewer for the workspaces
   they should see. Tenant memberships do not grant workspace access.
