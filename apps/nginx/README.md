# CogStack NGINX

One image with profiles for the platform gateway, NiFi, JupyterHub, MedCAT Trainer, and observability.
It uses the upstream image's entrypoint, environment substitution and DNS
resolver discovery. There is no custom entrypoint or configuration framework.

Adapted from [CogStack/CogStack-NiFi services/nginx](https://github.com/CogStack/CogStack-NiFi/tree/71b3d483747a504986205addb4d2b17f58f19a0b/services/nginx)
at `71b3d483747a504986205addb4d2b17f58f19a0b`. NiFi routes are retained;
startup uses NGINX's existing implementation and the health check invokes curl.
Trainer routes come from the existing MedCAT-trainer Helm chart. These are
modified copies; see `LICENSE`.

Build from the repository root:

```bash
docker build -t cogstacksystems/nginx:local apps/nginx
```

The image is published independently by [docker_build_nginx.yml](../../.github/workflows/docker_build_nginx.yml)
as `cogstacksystems/nginx` for `linux/amd64` and `linux/arm64`.

NiFi, JupyterHub and Trainer extend [one Compose definition](docker/docker-compose.proxy.yml).
Export `NGINX_IMAGE` to override the published image for all three. Dev stacks
and the gateway build `apps/nginx` as `cogstacksystems/nginx:local`.

Select the configuration with the upstream image's variable:

| Application | `NGINX_ENVSUBST_TEMPLATE_DIR` |
| --- | --- |
| Platform gateway | `/etc/nginx/templates/gateway` |
| NiFi (default) | `/etc/nginx/templates/nifi` |
| JupyterHub | `/etc/nginx/templates/jupyterhub` |
| MedCAT-trainer | `/etc/nginx/templates/medcat-trainer` |
| Observability | `/etc/nginx/templates/observability` |

Base image defaults are declared in `Dockerfile`. Treat template values
as trusted deployment configuration. The substitution filter preserves NGINX
variables such as `$host`.

## Shared gateway

Docker Compose and Helm select the same [gateway profile](profiles/gateway/nginx.conf.template).
Start the Docker backends on `cogstack-net` and issue an NGINX certificate using
the CogStack CA. The gateway joins that network and uses the same URLs as K3s.

```bash
make -C deployment cert nginx
make -C apps/nginx/docker start
```

The gateway listens on `https://localhost` and routes to the backends you run.
Set the upstream addresses in `env/nginx.env`. For Trainer on Docker, set
`BEHIND_RP=1` in Trainer and point `NGINX_TRAINER_UPSTREAM` at its HTTP frontend.
Use `NGINX_GATEWAY_PUBLIC_PORT` to choose a different host port and include the
browser-facing host and port in NiFi's `NIFI_WEB_PROXY_HOST`. Set `SECURITY_DIR`
to the certificate bundle's parent directory when using a custom location.
The Compose gateway verifies the NiFi, OpenSearch, and Dashboards upstream
certificates with the CogStack CA. [Gateway routes and Helm settings](../../deployment/charts/nginx/README.md)

## Application profiles

JupyterHub listens on HTTPS port `8443` with `/certificates/tls.crt` and
`/certificates/tls.key`. Set `NGINX_JUPYTER_UPSTREAM` to the Hub's host and port.
Readiness checks `/hub/health`.

For NiFi, mount the frontend certificate/key at `/certificates/nifi/nifi.pem`
and `/certificates/nifi/nifi.key`, and the upstream CA at
`/certificates/root/root-ca.pem`. Set `NIFI_UPSTREAM_HOST`,
`NIFI_UPSTREAM_PORT`, `NIFI_UPSTREAM_TLS_NAME` and `NIFI_WEB_PROXY_PORT` for
the deployment. TLS verification stays enabled. An optional
`NGINX_PROXY_CONTEXT_PATH` must start with `/` and have no trailing slash.

For MedCAT-trainer, mount static/media directories at `/home/api/static` and
`/home/api/media`. Set `MEDCAT_UPSTREAM_HOST` and `MEDCAT_SOLR_HOST` to the
backend service names. Defaults use ports 8000 and 8983, with NGINX listening
on 8001. In a trainer Pod, the backend host can remain `127.0.0.1`. The
configuration preserves Solr path rewriting, gzip, the `4000m` upload limit
and `3000s` read/send timeouts for model loading and transfers. Connections
use NGINX's default `60s` timeout; idle client keepalive uses `65s`.
TLS terminates at the deployment's external gateway.

For observability, NGINX listens on 8001 and routes `/grafana/`, `/prometheus/`
and `/alloy/` to their Compose services. Grafana's prefix is stripped;
Prometheus and Alloy prefixes are preserved.

Access logs include request time (`rt`), upstream response time (`urt`) and
upstream status (`us`).

The image runs as UID/GID `1000:1000` by default. To override these IDs, set
`NGINX_UID` and `NGINX_GID` to positive integers at build time.
Mount readable certificates and files. A read-only
root filesystem works with writable `/tmp`; size temporary storage for the
deployment's buffered uploads and responses.

Health endpoints listen on loopback port 8080 (`NGINX_HEALTH_PORT`).
`/healthz/live` checks NGINX alone; `/healthz/ready` checks the application
backend. Docker's health check uses readiness; Kubernetes exec probes can
call curl directly. The health port must differ from the application port.
