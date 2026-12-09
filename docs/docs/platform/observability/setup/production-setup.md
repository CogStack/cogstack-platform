# Production Setup Tutorial

This tutorial guides you through setting up the **CogStack Observability Stack** for production use.

If you're new, we recommend completing the [Quickstart Tutorial](../get-started/quickstart.md) first to get a simplified setup running.

By the end of the tutorial, you will have a complete stack offering all the observability features, customized to your usage. 

We will run the stack and then:

- Setup further *Probing* of our running services to get availability metrics
- Configure *Telemetry* like VM memory usage, and Elasticsearch index size, by running Grafana Alloy
- Enable *Alerting* based on our availability and a defined Service Level Objective (SLO)

---

## Start the stack

From a repository checkout, open `apps/observability/docker`. Set `GF_AUTH_ANONYMOUS_ENABLED=false` in a `.env` file in that directory to require sign-in to Grafana.

```bash
cd apps/observability/docker
docker compose up -d
```

Open `http://localhost/grafana` to view the dashboards.

## Configure probes and recording rules

Use the configuration in the Docker directory to specify which services and targets to monitor.

- Add availability targets under `alloy/probers/`. [Configure probes](./probing.md)
- Add SLO definitions and aggregations under `prometheus/recording-rules/`. [Enable alerting](./alerting.md)
- Start an Alloy exporter on each host you want to monitor. [Configure telemetry](./telemetry.md)
