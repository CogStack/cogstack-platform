# Quickstart

Run Grafana, Prometheus, and Alloy from the repository's Docker Compose configuration.

## Requirements

- Docker installed ([install Docker](https://docs.docker.com/get-docker/))
- Docker Compose installed ([install Docker Compose](https://docs.docker.com/compose/install/))
- A checkout of the CogStack Platform repository

## Start the stack

From the repository root, run the published images.

```bash
cd apps/observability/docker
docker compose up -d
```

Open `http://localhost/grafana` to see dashboards for the bundled probes.

## Probe your own web page

Append a target to `alloy/probers/probe-observability.yml` from the Docker directory.

```yaml
- targets:
    - https://google.com
  labels:
    name: google
    job: probe-my-own-site
```

Restart Alloy to load the probes.

```bash
docker compose restart alloy
```

Refresh the Grafana dashboard to see the new target.

## Next steps
This is the end of this quickstart tutorial, that enables probing availability of endpoints.

For the next steps we can:

- Look deeper into the observability dashboards, on [Dashboards Userguide](./userguide-tutorial.md)
- Productionise our deployment to enable further features  by following [Production Setup](../setup/production-setup.md)





