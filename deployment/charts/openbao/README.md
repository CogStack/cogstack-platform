# OpenBao on K3s

This chart wraps the [official OpenBao chart](https://openbao.org/docs/platform/k8s/helm/)
and runs a single TLS server with a persistent Raft volume. Install it separately
from the default stacks. The injector and CSI provider are off by default.

## Install

Use a cluster with a default StorageClass or set
`openbao.server.dataStorage.storageClass` in a Helm override. Prepare a TLS
certificate for the Service DNS names, including `openbao` and
`openbao.cogstack.svc` for the default namespace. Supply the certificate
chain and private key as the `openbao-tls` Secret.

Set `OPENBAO_CPU_MIN`, `OPENBAO_CPU_MAX` and `OPENBAO_RAM` in
`apps/openbao/env/openbao.env` for the server. Use `OPENBAO_K3S_WHITELIST` or
`OPENBAO_K3S_BLACKLIST` in the same file for [node placement](../../README.md#node-placement).
Run from the repository root, substituting the paths to your TLS files.

```bash
make -C deployment setup-k3s-namespace
source deployment/env/general.env
kubectl -n "$KUBE_NAMESPACE" create secret tls openbao-tls \
  --cert=/path/to/tls.crt --key=/path/to/tls.key
make -C deployment helm-values openbao && make -C deployment install openbao
kubectl -n "$KUBE_NAMESPACE" get pod openbao-0 -o wide
```

The installer returns before readiness so an operator can finish setup. Once
the pod is Running, [initialize a new volume](https://openbao.org/docs/commands/operator/init/)
once, then [unseal the server](https://openbao.org/docs/commands/operator/unseal/).
Keep the unseal keys and initial root token out of the checkout and Helm values.
Clients connect to `https://openbao:8200` in the release namespace.

Changing placement rolls the server pod. Check that the destination can
mount the existing volume, and plan to unseal after the restart. The
`ci/ci-values.yaml` file enables ephemeral development mode only for chart tests.
