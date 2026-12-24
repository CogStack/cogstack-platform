# MedCAT Service

Run these commands from the repository root. The published CPU image includes
both example packs, so the first run needs no local models. On ARM64, run
`export DOCKER_DEFAULT_PLATFORM=linux/arm64` first to override the shared
AMD64 default.

```sh
make -C apps/medcat-service/docker check-config
make -C apps/medcat-service/docker start
```

Startup waits for both services to report ready. The host ports bind to loopback.

| Service | Host URL | Docker network address |
| --- | --- | --- |
| Concept extraction | http://127.0.0.1:5555 | `medcat-service:5000` |
| De-identification | http://127.0.0.1:5556 | `medcat-service-deid:5000` |

Try the same sample on both endpoints. Look for the Kidney Failure annotation
on port 5555 and a redacted name in `result.text` on port 5556.

```sh
for port in 5555 5556; do
  curl -fsS --json '{"content":{"text":"John had been diagnosed with acute Kidney Failure the week before"}}' \
    "http://127.0.0.1:$port/api/process" | jq .result
done
```

## Configuration

Compose and [Helm/K3s](../../deployment/charts/medcat-service/README.md#configure)
share [medcat-service.env](env/medcat-service.env). Edit it or export overrides
before starting Compose or rendering Helm values. Both enable the demo at `/`
and metrics at `/metrics` by default. Set `APP_ENABLE_DEMO_UI=false` or
`APP_ENABLE_METRICS=false` to disable either endpoint.

Compose starts both models. Helm runs one model per release. Use synthetic
text with the bundled examples.

To share local packs, place them in `apps/medcat-service/models/` and export
the following from the repository root, adjusting the filenames as needed.

```sh
export MEDCAT_SERVICE_LOCAL_MODELS_PATH="$PWD/apps/medcat-service/models"
export MEDCAT_SERVICE_MODEL_PACK=/cat/models/custom/concepts.zip
export MEDCAT_SERVICE_DEID_MODEL_PACK=/cat/models/custom/deid.zip
```

Both platforms mount the directory at `/cat/models/custom`. MedCAT unpacks
ZIP files beside the archives, so the directory must be writable and available
at the same absolute path on each eligible K3s node. If the path is empty,
Compose mounts `apps/medcat-service/models/` and K3s skips the host mount.

Use `make -C apps/medcat-service/docker start-prod` to join an existing
`cogstack-net` network. Use `stop` or `stop-prod` to stop the corresponding stack.
