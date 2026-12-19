# MedCAT Trainer

The Docker Compose stack runs MedCAT Trainer, NGINX and Solr using published images.

Configure [medcat-trainer.env](env/medcat-trainer.env) and
[general.env](../../deployment/env/general.env). The stack joins an existing
Docker network named by `COGSTACK_DOCKER_NETWORK`, which defaults to `cogstack-net`.

From the repository root, run the following commands.

```bash
make -C apps/medcat-trainer/docker check-config
make -C apps/medcat-trainer/docker start
```

The NGINX endpoint is available on the configured `MCTRAINER_PORT`.
`make start-prod` applies the production overlay with stable container names.
Use `make logs` to follow the stack and `make stop` to stop it. Both configurations
share the named data volumes.

Run `make help` in the [docker directory](docker/Makefile) for all commands.
