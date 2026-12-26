# CogStack NGINX Helm chart

This chart exposes NGINX over HTTPS on port `443` through an internal `ClusterIP`
Service. Traefik forwards TLS connections to NGINX, which terminates HTTPS. It
proxies to NiFi over HTTPS and to OpenSearch, Dashboards, JupyterHub, OCR
Service, and Trainer over HTTP within the release namespace.

The chart selects the gateway profile from the `cogstacksystems/nginx` image
and supplies Kubernetes service addresses. Docker Compose uses the same profile.
[Gateway template](../../../apps/nginx/profiles/gateway/nginx.conf.template)

| HTTPS path | Backend | Client authentication |
| --- | --- | --- |
| `/nifi/`, `/nifi-api/` | NiFi on `8443` | NiFi login and API bearer tokens |
| `/opensearch/` | OpenSearch on `9200` | OpenSearch Security |
| `/dashboards/` | OpenSearch Dashboards on `5601` | Dashboards login |
| `/hub/`, `/user/`, `/services/` | JupyterHub on `80` | JupyterHub login |
| `/ocr/api/` | OCR Service on `8090` | None |
| `/trainer`, `https://trainer.cogstack/` | MedCAT Trainer on `8001` | Trainer login |

Load or refresh `nginx-tls` with `make -C deployment k3s-load-certs nginx`.
For a custom `tls.existingSecret`, include `tls.crt`, `tls.key` and the public
CA that signed NiFi's certificate as `ca.crt`. NGINX checks the upstream
certificate against that CA and `nifi.tlsName` (default `cogstack-nifi`).
[NiFi TLS setup and upgrades](../nifi/README.md#prerequisites)

The gateway certificate must cover the hostname
or IP that clients use. Set `NGINX_TLS_SANS` with `DNS:` or `IP:` prefixes when
issuing a certificate for a custom endpoint with `make -C deployment cert nginx`.

Run `make -C deployment k3s-load-auth nifi` to supply NiFi's login credentials.
NiFi reads the `nifi-auth` Secret at startup. NGINX forwards API bearer tokens
to NiFi. [NiFi credentials](../nifi/README.md#prerequisites)

Keep Traefik enabled and install its CRDs before installing this chart. The
single TLS passthrough route forwards `nifi.cogstack`, `jupyter.cogstack`,
`dashboards.cogstack`, and `trainer.cogstack` to NGINX. NGINX redirects `/` to
`/nifi/`, `/hub/`, and `/dashboards/` for the first three hosts. Point these names at Traefik's reachable external address
through DNS or hosts entries. Set custom hostnames under `ingress` in the chart
values and include them in `NGINX_TLS_SANS`.
The route also accepts `localhost` when local port `443` reaches Traefik;
`https://localhost/hub/` opens JupyterHub.

Direct-IP HTTPS uses the fallback for TLS connections without a hostname.
The certificate Make targets and `make -C deployment install nifi` automatically include
Traefik's advertised IPs, falling back to node IPs. Set `COGSTACK_PUBLIC_IP` in
`deployment/env/general.env` to override discovery for NAT or an external load balancer.

```bash
make -C deployment install nginx
```

For local changes on Colima with the Docker runtime, build and select the local
image. Use a fresh tag for subsequent profile changes so Helm rolls the gateway.

```bash
docker build -t cogstacksystems/nginx:local apps/nginx
helm upgrade --install cogstack-nginx deployment/charts/nginx -n cogstack \
  --set image.tag=local --set image.pullPolicy=Never --wait
```

`https://localhost/trainer` reaches Trainer after it is installed in the gateway
namespace. The gateway redirects `/trainer/` to `/trainer` and preserves the
query string. Trainer's root-relative API, static files, media, admin pages, and UI
navigation paths also route to Trainer. Configure
[Trainer's admin credentials](../medcat-trainer/README.md#installation).
`https://trainer.cogstack/` provides a hostname entry point when DNS and the
`nginx-tls` certificate cover that name. Set `ingress.trainerHost` to `""` to
use the path entry point only.

For local access, forward the NGINX Service. On a cluster without Traefik, set
`ingress.enabled: false` when installing this chart.

```bash
kubectl -n cogstack port-forward svc/cogstack-nginx 8443:443
```

Use `https://localhost:8443` with the trusted CA for the certificate.

The `ingress.host` Helm value sets the gateway's default server name and
the corresponding Traefik TLS hostname.

### Upstream services

Set `host` and `port` under `nifi`, `opensearch`, `dashboards`, `ocr`,
`jupyterhub`, or `trainer` to override a destination. An empty `host`
uses the default Service in the gateway's namespace. The standard releases
use `jupyter-hub:80` and `medcat-trainer:8001`. The renderer reads `clusterDomain`
from `CLUSTER_DOMAIN` in `general.env`. For a host override, supply the fully qualified
Service DNS name.

Set custom destinations in an NGINX Helm values file.

```yaml
jupyterhub:
  host: lab-jupyter-hub.jupyter.svc.cluster.local
  port: 80
trainer:
  host: lab-medcat-trainer.cogstack.svc.cluster.local
  port: 8002
```

Pass the file to `make -C deployment install nginx HELM_VALUES=/path/to/nginx-overrides.yaml`.

### OCR Service

Install OCR Service in the same namespace with `make -C deployment install ocr-service`.
The gateway serves OCR's REST API at `/ocr/api/`, including
`GET /ocr/api/health` and `POST /ocr/api/process`. Run
`make -C deployment helm-values nginx` to render the upstream port from
`OCR_SERVICE_PORT` in `deployment/env/ocr-service.env`. Re-render and upgrade
both charts after a port change. The OCR listener follows `service.port`.
