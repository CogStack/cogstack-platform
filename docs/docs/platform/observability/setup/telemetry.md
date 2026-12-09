# Telemetry

We can get telemetry from our services and VMs displayed in our dashboards. This telemetry gives us things like memory usage, and running container versions.

Using telemetry lets us get feedback from the stack, diagnose problems, and predict issues before they occur.

Grafana Alloy collects telemetry through these exporters.

- Node Exporter: This gives host metrics eg disk usage, memory
- Elastic Search Exporter: Get ES metrics like index size
- CAdvisor: This gives docker metrics, eg what containers are running

## Collect host and container metrics

Copy `apps/observability/docker` to each host you want to monitor. In that directory, set `PROMETHEUS_URL` to the central Prometheus endpoint and use `ALLOY_HOSTNAME` and `ALLOY_IP_ADDRESS` to label the metrics.

```bash
export PROMETHEUS_URL=http://monitoring-host/prometheus
export ALLOY_HOSTNAME=$(hostname)
export ALLOY_IP_ADDRESS=192.0.2.10
docker compose -p cogstack-observability-exporters up -d alloy-exporter
```

## Include Elasticsearch metrics

Choose one exporter service per host. `alloy-elasticsearch` includes host and container metrics and loads `alloy/elasticsearch.alloy`. Set `ELASTICSEARCH_URL`, `ELASTICSEARCH_USERNAME`, and `ELASTICSEARCH_PASSWORD` in the exporter environment before starting it.

```bash
docker compose -p cogstack-observability-exporters up -d alloy-elasticsearch
```
