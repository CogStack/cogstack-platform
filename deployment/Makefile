SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

load_kube_namespace = . ./env/general.env; namespace="$${KUBE_NAMESPACE:?Set KUBE_NAMESPACE in env/general.env}"

recipe_files := make/setup.mk make/certs.mk make/k3s-config.mk make/charts.mk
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
		'make setup-k3s-cluster-remote NODES="admin@server1 admin@server2 admin@server3"'
