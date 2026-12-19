# OpenSearch Dashboards

This app runs OpenSearch Dashboards against an existing OpenSearch stack.
Follow the [OpenSearch setup guide](../opensearch/README.md) to provision TLS
certificates and set the Dashboards service account password.

Configure [opensearch-dashboards.env](env/opensearch-dashboards.env) and the
shared [general.env](../../deployment/env/general.env). Start OpenSearch first
so the shared Docker network and upstream service are available.

From the repository root, run the following commands.

```bash
make -C apps/opensearch-dashboards/docker check-config
make -C apps/opensearch-dashboards/docker start
```

The default and production configurations require `KIBANA_PASSWORD`.
Use `make start-dev` for the development configuration, `make logs` to follow
logs and `make stop` to stop the default stack. Run `make help` in the
[docker directory](docker/Makefile) for all commands.
