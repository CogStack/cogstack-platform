# MedCAT Service Helm Chart

Deploy MedCAT Service for concept extraction or de-identification.

**Homepage:** <https://docs.cogstack.org/>

## Install

From the repository root, deploy to the platform namespace (default `cogstack`).

```sh
make -C deployment setup-k3s-namespace
make -C deployment helm-values medcat-service
make -C deployment install medcat-service
helm test medcat-service -n cogstack --logs
```

For a standalone release in the current namespace, use the published chart.

```sh
helm install medcat-service oci://registry-1.docker.io/cogstacksystems/medcat-service-helm --wait
helm test medcat-service --logs
```

To open the demo UI and API documentation for the platform install, run
`kubectl -n cogstack port-forward svc/medcat-service 5000:5000`. Visit
[the demo](http://localhost:5000) or [the API docs](http://localhost:5000/docs).

## Configure

Use `MEDCAT_SERVICE_K3S_WHITELIST` or `MEDCAT_SERVICE_K3S_BLACKLIST` for
[node placement](../../README.md#node-placement).

The chart and Compose share the image, model pack, internal port, logging and worker
defaults from `apps/medcat-service/env/medcat-service.env`. Set `MEDCAT_SERVICE_CPU_MIN`,
`MEDCAT_SERVICE_CPU_MAX` and `MEDCAT_SERVICE_RAM` there for each container.
After editing that file or `values.env.yaml`, regenerate `values.yaml` from the repository root.

```sh
make -C deployment helm-values medcat-service
```

For a single installation, pass an override file with
`make -C deployment install medcat-service HELM_VALUES=/path/to/overrides.yaml`.
The service listens on `service.port`. Compose host ports apply only to Docker.

### Model packs

The bundled examples are for testing with synthetic text. The default pack
extracts concepts. To run de-identification, use the following overrides.

```yaml
env:
  APP_MEDCAT_MODEL_PACK: /cat/models/examples/example-deid-model-pack.zip
  MEDCAT_DEID_MODE: true
  MEDCAT_DEID_REDACT: true
```

To download a pack on startup, set `model.downloadUrl`. The init container
saves the pack under `/models` and overrides `env.APP_MEDCAT_MODEL_PACK`.

```yaml
model:
  downloadUrl: https://example.org/models/my-model.zip
  name: my-model.zip
```

For a pack on an existing persistent volume claim, mount it into the pod.
Use `extraInitContainers` to populate the volume if needed. The chart's
`ci/initcontainer-values.yaml` shows a complete example with `extraManifests`.

```yaml
env:
  APP_MEDCAT_MODEL_PACK: /my/models/custom-model.zip
volumeMounts:
  - name: model-volume
    mountPath: /my/models
volumes:
  - name: model-volume
    persistentVolumeClaim:
      claimName: my-custom-pvc
```

### GPU support

For GPU de-identification, combine the DeID overrides with a compatible GPU
image and the runtime class configured on your cluster. For example, with
the NVIDIA device plugin and container runtime installed, use the following.

```yaml
image:
  repository: ghcr.io/cogstack/medcat-service-gpu
runtimeClassName: nvidia
resources:
  limits:
    nvidia.com/gpu: 1
env:
  APP_CUDA_DEVICE_COUNT: 1
  APP_TORCH_THREADS: -1
```

Check GPU access with `kubectl exec <pod-name> -- nvidia-smi`.

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| affinity | object | `{}` |  |
| autoscaling.enabled | bool | `false` |  |
| autoscaling.maxReplicas | int | `100` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| demoUi.footer.content | string | Default about footer for medcat service. | Markdown contents to be rendered in the demo UI. |
| demoUi.footer.custom | bool | `false` | Set to true to mount a custom markdown footer for the DemoUI. |
| demoUi.footer.existingConfigMap | object | `{}` | Optional: Reference an existing configmap for the custom footer markdown. Overrides demoUi.footer.content. |
| env.APP_ENABLE_DEMO_UI | bool | `true` |  |
| env.APP_ENABLE_METRICS | bool | `true` |  |
| env.APP_ENABLE_TRACING | bool | `false` |  |
| env.APP_LOG_LEVEL | string | `"INFO"` |  |
| env.APP_MEDCAT_MODEL_PACK | string | `"/cat/models/examples/example-medcat-v2-model-pack.zip"` |  |
| env.MEDCAT_ANNOTATIONS_ENTITY_OUTPUT_MODE | string | `"dict"` |  |
| env.MEDCAT_LOG_LEVEL | string | `"40"` |  |
| env.OTEL_EXPERIMENTAL_RESOURCE_DETECTORS | string | `"containerid,os"` |  |
| env.OTEL_EXPORTER_OTLP_ENDPOINT | string | `"http://<unused>:4317"` |  |
| env.OTEL_EXPORTER_OTLP_PROTOCOL | string | `"grpc"` |  |
| env.OTEL_LOGS_EXPORTER | string | `"none"` |  |
| env.OTEL_METRICS_EXPORTER | string | `"none"` |  |
| env.OTEL_PYTHON_FASTAPI_EXCLUDED_URLS | string | `"/api/health,/metrics"` |  |
| env.OTEL_RESOURCE_ATTRIBUTES | string | `"k8s.pod.uid=$(K8S_POD_UID),k8s.pod.name=$(K8S_POD_NAME),k8s.namespace.name=$(K8S_POD_NAMESPACE),k8s.node.name=$(K8S_NODE_NAME)"` |  |
| env.OTEL_SERVICE_NAME | string | `"medcat-service"` |  |
| env.OTEL_TRACES_EXPORTER | string | `"otlp"` |  |
| env.SERVER_GUNICORN_MAX_REQUESTS | string | `"100000"` |  |
| env.SERVER_PORT | string | `"{{ .Values.service.port }}"` |  |
| env.SERVER_THREADS | string | `"1"` |  |
| env.SERVER_WORKERS | string | `"1"` |  |
| env.SERVER_WORKER_TIMEOUT | string | `"300"` |  |
| envValueFrom | object | `{"K8S_NODE_NAME":{"fieldRef":{"fieldPath":"spec.nodeName"}},"K8S_POD_NAME":{"fieldRef":{"fieldPath":"metadata.name"}},"K8S_POD_NAMESPACE":{"fieldRef":{"fieldPath":"metadata.namespace"}},"K8S_POD_UID":{"fieldRef":{"fieldPath":"metadata.uid"}}}` | Allow setting env values from field/configmap/secret references. Defaults to include k8s details for observability. |
| extraInitContainers | list | `[]` | Additional templated init containers. |
| extraManifests | list | `[]` | Additional templated Kubernetes resources. |
| fullnameOverride | string | `""` |  |
| hostAliases | list | `[]` |  |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"cogstacksystems/medcat-service@sha256:7d90685182344e47c8357bc3dc8adcf8d3db1be82728edf942c6d3dd657b167c"` | Full image reference or repository. A bare repository uses the chart appVersion. |
| image.tag | string | `""` | Override the image tag or digest with this tag. |
| imagePullSecrets | list | `[]` |  |
| ingress.annotations | object | `{}` |  |
| ingress.className | string | `""` |  |
| ingress.enabled | bool | `false` |  |
| ingress.hosts[0].host | string | `"chart-example.local"` |  |
| ingress.hosts[0].paths[0].path | string | `"/"` |  |
| ingress.hosts[0].paths[0].pathType | string | `"ImplementationSpecific"` |  |
| ingress.tls | list | `[]` |  |
| livenessProbe.httpGet.path | string | `"/api/health/live"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| model | object | `{}` | Set downloadUrl and optionally name to download a model pack at startup. |
| nameOverride | string | `""` |  |
| networkPolicy.egress.egressRules | list | `[]` |  |
| networkPolicy.egress.enabled | bool | `false` |  |
| networkPolicy.enabled | bool | `true` |  |
| nodeSelector | object | `{}` |  |
| podAnnotations | object | `{}` |  |
| podLabels | object | `{}` |  |
| podSecurityContext | object | `{}` |  |
| readinessProbe.httpGet.path | string | `"/api/health/ready"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| replicaCount | int | `1` |  |
| resources | object | `{"limits":{"cpu":"2","memory":"2Gi"},"requests":{"cpu":"1","memory":"2Gi"}}` | CPU and memory per MedCAT Service container. |
| runtimeClassName | string | `""` |  |
| securityContext | object | `{}` |  |
| service.port | int | `5000` |  |
| service.type | string | `"ClusterIP"` |  |
| serviceAccount.annotations | object | `{}` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| serviceAccount.name | string | `""` |  |
| serviceMonitor | object | `{"enabled":false,"interval":"10s","labels":{},"path":"/metrics","scheme":"http","tlsConfig":{}}` | Requires the Prometheus Operator and APP_ENABLE_METRICS. |
| startupProbe.failureThreshold | int | `30` |  |
| startupProbe.httpGet.path | string | `"/api/health/ready"` |  |
| startupProbe.httpGet.port | string | `"http"` |  |
| startupProbe.initialDelaySeconds | int | `2` |  |
| startupProbe.periodSeconds | int | `10` |  |
| tolerations | list | `[]` |  |
| updateStrategy.type | string | `"RollingUpdate"` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` |  |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v1.14.2](https://github.com/norwoodj/helm-docs/releases/v1.14.2)
