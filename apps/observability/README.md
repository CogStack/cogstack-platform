# Cogstack Observability Stack

This project runs a stack for observability of deployed software.

It provides the following features:
- Dashboards for availability
- Telemetry of infrastructure such as host memory usage, and elasticsearch index size
- Alerting based on a defined Service Level Objective (SLO) and burn rates
- Blackbox Probing of services to find service level indicators of uptime and latency
- A working inventory of what is running where

The [Docker Compose stack](docker/) runs Grafana, Prometheus, and Alloy behind the shared NGINX proxy.

See the [full documentation](../../docs/docs/platform/observability/index.md).

## Docker Compose

From the repository root, start the published images.

```bash
cd apps/observability/docker
docker compose up -d --remove-orphans
```

Open `http://localhost/grafana` for dashboards. The proxy also serves `/prometheus/` and `/alloy/`. Set `OBSERVABILITY_PORT` to use a different host port.

To build from source, run this from `apps/observability/docker`.

```bash
docker compose -f docker-compose.base.yml -f docker-compose.dev.yml up -d --build
```
