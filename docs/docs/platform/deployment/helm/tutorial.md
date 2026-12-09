# Tutorial

This tutorial installs MedCAT Service with Helm. You need access to a Kubernetes cluster and the Helm CLI.

## Install MedCAT Service

```bash
helm install my-medcat oci://registry-1.docker.io/cogstacksystems/medcat-service-helm --wait --timeout 10m0s
```

To customize the chart, save your values in a YAML file and pass it to `helm install` with `--values values.yaml`. For example, `replicaCount: 3` runs three replicas.

## Test

Run the tests bundled with the chart.

```bash
helm test my-medcat --logs
```

