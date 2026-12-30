SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

load_kube_namespace = . ./env/general.env; namespace="$${KUBE_NAMESPACE:?Set KUBE_NAMESPACE in env/general.env}"

recipe_files := make/setup.mk make/certs.mk make/k3s-config.mk make/charts.mk
ifeq ($(firstword $(MAKECMDGOALS)),setup-k3s-cluster-remote)
# Treat every following goal as an SSH destination, even if it is named "install".
remote_hosts := $(wordlist 2,$(words $(MAKECMDGOALS)),$(MAKECMDGOALS))
.SUFFIXES:
.DEFAULT: ;

.PHONY: setup-k3s-cluster-remote
setup-k3s-cluster-remote: export remote_nodes := $(or $(remote_hosts),$(NODES))
setup-k3s-cluster-remote: ## Install prerequisites, initialize the first server, and join the rest over SSH
	@read -r -a nodes <<< "$$remote_nodes"; \
	bash scripts/installation_utils/setup_k3s_cluster.sh "$${nodes[@]}"
else ifeq ($(firstword $(MAKECMDGOALS)),k3s-delete-configmap)
# A ConfigMap name such as "install" must never run another recipe.
.SUFFIXES:
.DEFAULT: ;
ifneq ($(words $(MAKECMDGOALS)),2)
$(error Use make k3s-delete-configmap <name>)
endif

override configmap_name := $(word 2,$(MAKECMDGOALS))
export configmap_name

.PHONY: k3s-delete-configmap
k3s-delete-configmap: ## Delete one ConfigMap by name (make k3s-delete-configmap <name>)
	@set -e; \
	$(load_kube_namespace); \
	kubectl -n "$$namespace" delete configmap --ignore-not-found -- "$$configmap_name"
else
include make/arguments.mk $(recipe_files)

.PHONY: help

# Use the first comment in each recipe file as its help section heading.
help: ## Show deployment commands
	@printf '%s\n' 'Deployment commands'
	@awk -F ':.*## ' ' \
		FNR == 1 && /^# / { printf "\n%s\n", substr($$0, 3); next } \
		NF == 2 && $$1 ~ /^[[:alnum:]_-]+$$/ { printf "  %-30s  %s\n", $$1, $$2 }' \
		Makefile $(recipe_files)
	@printf '\n%s\n  %s\n' 'Remote setup example' \
		'make setup-k3s-cluster-remote admin@server1 admin@server2 admin@server3'
endif
