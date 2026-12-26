# OCR-Service

[![docker_build_ocr-service](https://github.com/CogStack/cogstack-platform/actions/workflows/docker_build_ocr_service.yml/badge.svg)](https://github.com/CogStack/cogstack-platform/actions/workflows/docker_build_ocr_service.yml)
[![test_ocr-service](https://github.com/CogStack/cogstack-platform/actions/workflows/test_ocr_service.yml/badge.svg)](https://github.com/CogStack/cogstack-platform/actions/workflows/test_ocr_service.yml)
[![codeql-analysis-ocr-service](https://github.com/CogStack/cogstack-platform/actions/workflows/codeql.yml/badge.svg)](https://github.com/CogStack/cogstack-platform/actions/workflows/codeql.yml)
[![docker_smoke_ocr-service](https://github.com/CogStack/cogstack-platform/actions/workflows/docker_smoke_ocr_service.yml/badge.svg)](https://github.com/CogStack/cogstack-platform/actions/workflows/docker_smoke_ocr_service.yml)

## Introduction

This is a Python replacement for the previous Tika service, aiming to resolve scalability and performance issues. It relies on Tesseract OCR without the ambiguities of the Tika framework.

## Processing performance:

On a 1 core cpu (M4 max 4.5 Ghz /core) and 1 GB ram (8Ghz+) machine, CPU only processing:
 
 - OCR: 60 docs / min
 - NO_OCR:  / min

1 Doc used for test: ~ 475 words or 2750 characters

## Asking questions

Feel free to ask questions on the github issue tracker or on our [discourse website](https://discourse.cogstack.org) which is frequently used by our development team!  

## Dependencies

Python 3.11+ and [uv](https://docs.astral.sh/uv/). The Docker image uses Python 3.14.
[`pyproject.toml`](./pyproject.toml) lists runtime dependencies and the `dev` group.
After editing dependencies, run `uv lock` and commit [`uv.lock`](./uv.lock) alongside the change.

Pillow package deps, see <https://pillow.readthedocs.io/en/stable/installation.html>

Tesseract OCR <https://tesseract-ocr.github.io/tessdoc/Downloads.html>

Docker (optional, but recommended for deployments) version 21.10+

## Local development dependencies

LibreOffice 7.4+ with UNO bindings. The interpreter selected by `LIBRE_OFFICE_PYTHON_PATH`
must be able to import `uno` and the same version of `unoserver` as the application.
The Docker build sets this up automatically.

Tesseract OCR and its dependencies.

Windows: run inside WSL (preferably Ubuntu). Native Windows paths are not maintained; install dependencies from the Dockerfile.

## Development quick start

Run these commands from `apps/ocr-service/`.

```bash
# Install the locked runtime and development dependencies into .venv
uv sync --locked --python 3.14
source .venv/bin/activate

# Start in debug mode with defaults from ./env/ocr-service.env
bash start_service_debug.sh
```

In a second terminal, verify the service:

```bash
curl -fsS http://127.0.0.1:8090/api/health
curl -fsS http://127.0.0.1:8090/api/ready
curl -fsS http://127.0.0.1:8090/api/info
```

Useful development commands:

```bash
# Lint
ruff check .

# Type check
mypy .

# Tests
python3 -m unittest discover -s ocr_service/tests -p 'test_*.py'
```

## Running CI checks locally

From `apps/ocr-service/`, build the Docker test image and run the same checks as GitHub Actions.
The test stage uses the service's Python environment, Tesseract and LibreOffice.

```bash
docker build --target test -t cogstack-ocr:test .
docker run --rm cogstack-ocr:test python -m mypy .
docker run --rm --init cogstack-ocr:test
```

The last command runs all tests under `ocr_service/tests/`. A build without
`--target` produces the production image and excludes test fixtures and development tools.

## Starting the service

Docker (prebuilt image) — `cd docker && make start` or `docker compose up -d`.

Docker (local build/dev) — `cd docker && make start-dev-build`.

Console/debug: `bash start_service_debug.sh` (loads `env/ocr-service.env`)

For a local production run, load the settings in the same shell.

```bash
set -a
source ../../deployment/env/general.env
OCR_TMP_DIR="${OCR_TMP_DIR:-$PWD/tmp}"
source env/ocr-service.env
set +a
bash start_service_production.sh
```

## Makefile commands (docker)

The repository includes a helper `Makefile` at `docker/Makefile` for Docker-based workflows.
Run commands from the `docker/` directory:

```bash
cd docker
make <target>
```

Compose loads `deployment/env/general.env` and `env/ocr-service.env`.
Override these paths with `COGSTACK_GENERAL_ENV_FILE` and `COGSTACK_OCR_SERVICE_ENV_FILE`.
The default entry point includes the base configuration. The Makefile applies
the dev and prod overlays over that base. Run `make help` for the full list of commands.

Available targets:

- `make check-config` - validate the default, dev and prod Compose configurations.
- `make start-dev` - start the local development stack (base + dev overlay).
- `make start-dev-build` - build and start local development stack.
- `make start` - start the default stack using `docker-compose.yml`.
- `make start-prod` - start production-like stack (`docker-compose.base.yml` + `docker-compose.prod.yml`).
- `make stop` - stop the default stack.
- `make stop-dev` - stop the development stack.
- `make stop-prod` - stop the production stack.
- `make stop-all` - stop all stacks.
- `make down`, `make down-dev`, `make down-prod`, `make down-all` - stop and remove containers.
- `make logs` - follow the default stack logs.
- `make logs-dev` - follow the development stack logs.
- `make logs-prod` - follow the production stack logs.
- `make health-check` - call `/api/health` and print JSON output.
- `make show-env` - show the image and ports.

Default and production use the Compose project name `ocr-service`.
Development uses `ocr-service-dev`. If an earlier deployment used the generic
`docker` project, remove its OCR containers with the previous Compose
configuration before starting the new project.

## Docker images

The following docker images are available

```text
  cogstacksystems/ocr-service:latest
```

## Available models

Currently, only Tesseract models are supported.
You can load models by setting the `OCR_SERVICE_TESSERACT_LANG` variable, you can load multiple models at the same time, example: English + Latin + French `OCR_SERVICE_TESSERACT_LANG=eng+lat+fra`.

**For performance reasons it is recommended that you load only one model at a time, as processing time will increase slightly per model loaded.**

## API specification

The Service, by default, will be listening on port `8090` and the returned content extraction result will be represented in JSON format.

Check `http://localhost:8090/docs` for input information.

The service exposes:

- *GET* `/api/health` - returns `{"status": "healthy"}`,
- *GET* `/api/ready` - returns readiness for OCR processing (`200` when ready, `503` when not ready),
- *GET* `/api/info` - returns information about the service with its configuration,
- *POST* `/api/process` accepts raw bytes, a multipart `file` or a JSON record.
- *POST* `/api/process_file` requires a multipart `file`.
- *POST* `/api/process_bulk` is a placeholder.

### Choose the mode per request

Both processing endpoints accept the optional `OCR_OPERATION_MODE` query parameter.
The same service handles both modes on port `8090`.

- `OCR` (default) runs Tesseract on images and rendered pages.
- `NO_OCR` extracts available text, including the text layer of a PDF, without
  running Tesseract. Images and scanned PDFs without a text layer return empty text.

Values are case-sensitive. An unsupported value returns HTTP 422.

```bash
curl -fsS -F file=@ocr_service/tests/resources/docs/generic/pat_id_1.pdf \
  'http://localhost:8090/api/process?OCR_OPERATION_MODE=NO_OCR' | jq
```

When the service intentionally bypasses OCR, `result.metadata.ocr_skipped` is
`true` even if it extracted text. This includes plain text in either mode.
A successful extraction with no text returns HTTP 200 and `success: "True"`.

#### Upgrading from separate containers

Use `make -C docker start-dev-build` to run this checkout. Older images ignore
the query parameter. Check that `/docs` lists `OCR_OPERATION_MODE` before moving
text-only callers from port `8091` to `8090` with `?OCR_OPERATION_MODE=NO_OCR`.
In NiFi, use `http://ocr-service:8090/api/process?OCR_OPERATION_MODE=NO_OCR`.
Retire the previous text-only container or Helm release after migrating callers.

### JSON records

For `/api/process`, include `binary_data` with the base64-encoded document.
Use `null` when the record has no attachment. The response preserves the other
record fields in `footer`.

```json
{
  "binary_data": "b2NyIHNlcnZpY2U=",
  "footer": {
    "id": 1,
    "source_system_id": 201102
  }
}
```

the result will have the following format:

```json
{
  "result": {
    "text": "........",
    "footer": {
      "id": 1,
      "source_system_id": 201102 
    },
    "metadata": {
      "content-type": "...",
      "pages": "...",
      "confidence": "...",
      "elapsed_time": "...",
      "log_message": "..."
    },
    "success": "True",
    "timestamp": "....."
  }
}
```

Supports most document formats: pdf, html, doc(x), rtf, odt and also the image formats: png, jpeg/jpg, jpx, tiff, bmp.

## Example use

Using `curl` to send the document to server instance running on localhost on port `8090`:

```bash
curl -F file="@ocr_service/tests/resources/docs/generic/pat_id_1.rtf" \
  http://localhost:8090/api/process | jq
```

output

```json
{
  "result": {
    "text": "This is an example of a clinical document\n\nThe patient’s name is Bart Davidson.\n\nHis carer’s Name Paul Wayne.\n\nHis telephone number is 07754828992\n\nHis Address is 61 Basildon Way,\n\nEast Croyhurst,\n\nAngelton,\n\nAL64 9HT\n\nHis mother’s name is Pauline Smith.\n\nHe is on 100mg Paracetamol, 20 milligrams clozapine\n",
    "metadata": {
      "content-type": "application/rtf",
      "pages": 1,
      "elapsed_time": "0.9800",
      "log_message": ""
    },
    "success": "True",
    "timestamp": "2023-02-05 13:52:25.707112"
  }
}
```

## Current limitations

LibreOffice conversions are single-threaded per worker. To process documents in parallel, use multiple workers or multiple service containers. See the [OCR scenarios](#ocr-ing-scenarios) section for guidance.

Another bottleneck is resource sharing. By default a worker can use all cores and splits documents into pages to OCR on separate cores, which is fast but can cause CPU contention.
You can control this; see the [resource management section](#resource-management) for setup guidance.

## Resource management

This service is fast but it is resource intensive, and will attempt to use all cores on your machine. You can spin up multiple docker services in the hopes of having multiple requests handled at the same time.

Edit `docker/docker-compose.base.yml`, duplicate the `ocr-service` service, and set
`OCR_SERVICE_CPU_THREADS` and `OCR_SERVICE_CONVERTER_THREADS` to `cores / service_count`.
Rename the service/container and update ports (e.g., 8091/8092/8093).

`OCR_WEB_SERVICE_THREADS` is deprecated and forced to 1; use `OCR_WEB_SERVICE_WORKERS` to scale parallel requests and adjust CPU/converter threads accordingly. See the [OCR-ing scenarios](#ocr-ing-scenarios) section.

## OCR-ing scenarios

The speed of the service depends on several factors: image size, page count, number of cores, and CPU clock speed. Both core count and core speed matter for optimal performance.

There are three relevant configuration variables that you will need to take into account when trying to divide resources across services: OCR_WEB_SERVICE_WORKERS (parallel worker processes), OCR_SERVICE_CPU_THREADS, OCR_SERVICE_CONVERTER_THREADS. See the [config variables section](#config-variables) for a description of each setting.

Timeouts are more likely with higher DPI settings. Increase `OCR_SERVICE_TESSERACT_TIMEOUT` if you are seeing response timeouts. Increase `OCR_SERVICE_LIBRE_OFFICE_PROCESS_TIMEOUT` if conversions time out.

Below are some sample scenarios you might come across.

### Docs with high page count

If your documents have many pages (10+), limit the number of service instances based on available resources. For example, on a 64-core machine you could run 4 instances, each with access to 8 cores. Performance also depends on document type; large images may need higher DPI than the default 200, which improves quality but increases processing time. In that case, lower the number of services and increase core allocation.

### Single page docs

This is a reasonable scenario to run many services and limit each service to 1 core: `OCR_SERVICE_CPU_THREADS = OCR_SERVICE_CONVERTER_THREADS = 1`. Spin up as many services as you want; each service will use one CPU.

### Images

Since images do not go through the doc conversion process, you can increase `OCR_WEB_SERVICE_WORKERS` and set
`OCR_SERVICE_CPU_THREADS = OCR_SERVICE_CONVERTER_THREADS = CPU_COUNT / OCR_WEB_SERVICE_WORKERS` to balance cores.

## Config variables

[ocr-service.env](env/ocr-service.env) sets the image release, port, CPU and memory,
temporary storage size, OCR settings and Gunicorn options for both Compose and
[Helm/K3s](../../deployment/charts/ocr-service/README.md#configuration). You can
export individual shared settings or set `COGSTACK_OCR_SERVICE_ENV_FILE` to the
absolute path of a complete copy of the file.

Compose reads the file when you run `make start`. For K3s, run
`make -C deployment helm-values ocr-service` from the repository root before
installing or upgrading. The Compose gateway reads `OCR_SERVICE_PORT` directly.
For K3s, re-render and upgrade NGINX after a port change.
`OCR_SERVICE_EXTERNAL_PORT` only affects the Docker host.

The defaults below come from `ocr_service/settings.py`. The env file overrides
some of them for deployed containers.

```text
OCR_SERVICE_DEBUG_MODE - default false; enables FastAPI debug mode and relaxed LibreOffice startup behavior.

OCR_TMP_DIR - default "./tmp" relative to the repo; temp files and LibreOffice profiles live here.

OCR_TESSDATA_PREFIX - default is OS-specific: macOS "/opt/homebrew/share/tessdata"; Linux "/usr/share/tesseract-ocr/5/tessdata" (fallback "/usr/share/tesseract-ocr/4.00/tessdata"). Override to point at custom Tesseract models.

OCR_SERVICE_TESSERACT_LANG - default "eng", language we are trying to ocr, only English is tested within the unittest, therefore expect variable results with anything else

OCR_WEB_SERVICE_THREADS - deprecated; forced to 1. Use OCR_WEB_SERVICE_WORKERS to scale parallel processing.

OCR_SERVICE_LOG_LEVEL - default 10, possible values : 50 - CRITICAL, 40 - ERROR, 30 - WARNING, 20 - INFO, 10 - DEBUG, 0 - NOTSET

OCR_SERVICE_PORT - default 8090

OCR_SERVICE_TESSERACT_TIMEOUT - default 30 seconds, how much should we wait to OCR a document's image (not the doc itself) before timing out and cancelling the request

OCR_SERVICE_TESSERACT_NICE - priority for custom engines (default -18). The bundled engine ignores it.

OCR_SERVICE_TESSERACT_CUSTOM_CONFIG_FLAGS - optional flags for custom engines. The bundled engine ignores them.

OCR_SERVICE_CPU_THREADS - OCR threads per worker (default 1)

OCR_SERVICE_CONVERTER_THREADS - PDF conversion threads per worker (default 1)

OCR_SERVICE_IMAGE_DPI - default 200 DPI, tesseract image DPI rendering resolution, higher values might mean better text quality at the cost of processing speed

OCR_CONVERT_GRAYSCALE_IMAGES - default true; converts images to grayscale before OCR to reduce noise.

OCR_SERVICE_LIBRE_OFFICE_PROCESS_TIMEOUT - default 100 seconds, used for converting docs to pdf.

OCR_SERVICE_LIBRE_OFFICE_LISTENER_PORT_RANGE - optional override (e.g. "(9900, 9902)") to pin LibreOffice listener ports.

OCR_WEB_SERVICE_WORKERS - number of worker processes running in parallel; balance CPU_THREADS and CONVERTER_THREADS accordingly

LIBRE_OFFICE_NETWORK_INTERFACE - default "localhost"; interface used by unoserver.

LIBRE_OFFICE_PYTHON_PATH / LIBRE_OFFICE_EXEC_PATH - optional overrides for LibreOffice paths.
```

The production startup script reads these Gunicorn settings on both platforms.

```text
OCR_SERVICE_HOST - bind host (default "0.0.0.0" in env templates)
OCR_SERVICE_WORKER_CLASS - "sync" or "gthread" (env default is "sync")
OCR_SERVICE_GUNICORN_LOG_FILE_PATH - access log target ("/dev/null" on both platforms, use "-" for stdout)
OCR_SERVICE_GUNICORN_LOG_LEVEL
OCR_SERVICE_GUNICORN_MAX_REQUESTS, OCR_SERVICE_GUNICORN_MAX_REQUESTS_JITTER
OCR_SERVICE_GUNICORN_TIMEOUT, OCR_SERVICE_GUNICORN_GRACEFUL_TIMEOUT
```
