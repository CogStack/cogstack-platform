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

Set the image, ports and model packs in [medcat-service.env](env/medcat-service.env).
Place custom packs in `apps/medcat-service/models/` and use their container
paths, for example `MEDCAT_SERVICE_MODEL_PACK=/cat/models/custom/my-pack.zip`.
The DeID service uses `MEDCAT_SERVICE_DEID_MODEL_PACK`. The example packs are
for testing. Use synthetic text when trying them.

Use `make -C apps/medcat-service/docker start-prod` to join an existing
`cogstack-net` network. Use `stop` or `stop-prod` to stop the corresponding stack.
