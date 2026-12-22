# OpenBao

For K3s, see the [OpenBao Helm chart](../../deployment/charts/openbao/README.md)
for TLS, storage and hostname placement.

The Docker Compose stack runs OpenBao in an in-memory development mode or as a
persistent server with TLS and Raft storage.

Set `OPENBAO_CPU_MIN`, `OPENBAO_CPU_MAX` and `OPENBAO_RAM` in
[openbao.env](env/openbao.env) for both Compose modes and Helm/K3s.

Configure [openbao.env](env/openbao.env) and the shared
[general.env](../../deployment/env/general.env). From the repository root, run
the following commands.

```bash
make -C apps/openbao/docker check-config
make -C apps/openbao/docker start-dev
```

The default development server binds to localhost on `OPENBAO_HOST_PORT`
(8200 by default).

For the persistent server, provision `tls.crt` and `tls.key` in
`apps/openbao/local-server/tls`, or set `OPENBAO_TLS_DIR` to the certificate
directory. The persistent server uses port 8201 by default through its Makefile.

```bash
make -C apps/openbao/docker start-prod
```

The production overlay uses the `openbao-server` project and preserves its
named data volume. Use `make stop-dev`, `make stop-prod`, and the corresponding
logging commands to manage the two modes. The existing app-level
`make start-openbao` and `make start-openbao-dev` targets also remain available.

Run `make help` in the [docker directory](docker/Makefile) for all commands.
