#!/usr/bin/env bash
# Start Community Edition locally with Minikube, Helm and Python 3 with PyYAML.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

profile=cogstack-platform
export MINIKUBE_HOME="$HOME/.minikube-${HOSTNAME}"
export KUBECONFIG="$HOME/.kube/config-${HOSTNAME}"

# Prepare both releases and their nested dependencies before starting the cluster.
helm repo add opensearch https://opensearch-project.github.io/helm-charts/
../../.github/scripts/helm-recursive-dependency-update.py medcat-service ce

minikube start -p "$profile" --cni=calico --cpus=no-limit --memory=no-limit
minikube addons enable metrics-server -p "$profile"
minikube dashboard -p "$profile" --url=true &

helm upgrade --install medcat-service ./medcat-service --wait --timeout 5m
helm test medcat-service --logs
helm upgrade --install cogstack ./ce --wait --timeout 30m
