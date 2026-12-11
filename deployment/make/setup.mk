# Cluster setup

.PHONY: setup-all setup-install-pre-requisites setup-k3s-cluster-init setup-k3s-storage setup-verify setup-k3s-namespace

setup-install-pre-requisites:
	bash scripts/installation_utils/install_os_tools_and_software.sh

setup-k3s-cluster-init:
	bash scripts/installation_utils/setup_kubernetes_cluster.sh k3s server --cluster-init
	$(MAKE) setup-k3s-storage

setup-k3s-storage: ## Apply the local volume settings to this K3s cluster
	sudo bash scripts/installation_utils/setup_k3s_storage.sh

setup-k3s-namespace: ## Create the namespace configured in env/general.env
	@set -eo pipefail; \
	$(load_kube_namespace); \
	kubectl create namespace "$$namespace" --dry-run=client -o yaml | \
		kubectl apply --server-side --field-manager=cogstack-namespace -f -

setup-verify: ## Check local Docker, Docker Compose, and K3s access without sudo
	bash scripts/installation_utils/verify_docker.sh
	bash scripts/installation_utils/verify_k3s.sh

# Cluster initialization installs K3s after checking the storage mounts.
setup-all: ## Install prerequisites, initialize K3s, create the namespace, and verify
	INSTALL_K3S=false $(MAKE) setup-install-pre-requisites
	$(MAKE) setup-k3s-cluster-init
	$(MAKE) setup-k3s-namespace
	$(MAKE) setup-verify
