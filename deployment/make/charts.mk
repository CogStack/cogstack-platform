# Helm values and releases

helm_values_targets := helm-values-nifi helm-values-nginx helm-values-opensearch helm-values-opensearch-dashboards

.PHONY: helm-values helm-values-all $(helm_values_targets)

helm-values: ## Render values.yaml from env files (CHART=all by default)
	@chart="$${CHART:-all}"; \
	case "$$chart" in \
		nifi|nginx|opensearch|opensearch-dashboards|all) $(MAKE) "helm-values-$$chart";; \
		*) printf 'Set CHART to nifi, nginx, opensearch, opensearch-dashboards, or all.\n' >&2; exit 2;; \
	esac

helm-values-all: $(helm_values_targets)

$(helm_values_targets):
	@bash scripts/utils/render_helm_values.sh "$(@:helm-values-%=%)"

.PHONY: install helm-install helm-install-all helm-install-nifi helm-install-nginx helm-install-nifi-stack
.PHONY: helm-install-opensearch helm-install-opensearch-dashboards helm-install-opensearch-stack
.PHONY: helm-install-jupyter-hub

install: ## Install or upgrade a chart or stack (CHART=all by default)
	@chart="$${CHART:-all}"; \
	case "$$chart" in \
		all|nifi-stack|opensearch-stack|nifi|nginx|opensearch|opensearch-dashboards|jupyter-hub) \
			$(MAKE) "helm-install-$$chart";; \
		*) printf 'Unknown chart or stack %s. See deployment/README.md for install options.\n' "$$chart" >&2; exit 2;; \
	esac

helm-install:
	@bash scripts/utils/helm_install.sh

# Full installs apply both runtime ConfigMaps during preparation.
helm_install_prepared := 0

helm-install-all: prepare
	$(MAKE) helm-install-nifi-stack helm_install_prepared=1
	$(MAKE) helm-install-opensearch-stack helm_install_prepared=1 BOOTSTRAP_OPENSEARCH_SECURITY=0

ifneq ($(helm_install_prepared),1)
helm-install-nginx: k3s-load-env-nginx
helm-install-opensearch: k3s-load-env-opensearch
endif

helm-install-nifi helm-install-nginx helm-install-opensearch \
helm-install-opensearch-dashboards helm-install-jupyter-hub:
	$(MAKE) helm-install CHART=$(@:helm-install-%=%)

helm-install-nifi-stack: helm-install-nifi
	$(MAKE) helm-install-nginx

helm-install-opensearch-stack:
	@if [ "$${BOOTSTRAP_OPENSEARCH_SECURITY:-1}" = 1 ]; then \
		$(MAKE) k3s-load-auth-opensearch-dashboards && $(MAKE) k3s-load-auth-opensearch; \
	fi
	$(MAKE) helm-install-opensearch HELM_VALUES=
	$(MAKE) helm-install-opensearch-dashboards

.PHONY: uninstall helm-delete-opensearch-volumes

uninstall: ## Uninstall an explicit CHART or stack and retain NiFi and OpenSearch PVCs
	@set -e; \
	chart="$${CHART:?Set CHART to a chart or stack listed in deployment/README.md}"; \
	case "$$chart" in \
		nifi-stack) releases=(cogstack-nginx cogstack-nifi);; \
		opensearch-stack) releases=(opensearch-dashboards opensearch);; \
		nifi|nginx) releases=("cogstack-$$chart");; \
		opensearch|opensearch-dashboards|jupyter-hub) releases=("$$chart");; \
		*) printf 'Unknown chart or stack %s. See deployment/README.md for uninstall options.\n' "$$chart" >&2; exit 2;; \
	esac; \
	$(load_kube_namespace); \
	for release in "$${releases[@]}"; do \
		helm uninstall "$$release" -n "$$namespace" --ignore-not-found \
			--cascade foreground --wait --timeout "$${HELM_TIMEOUT:-10m}"; \
	done

helm-delete-opensearch-volumes: ## Delete OpenSearch data PVCs after uninstalling
	@set -e; \
	$(load_kube_namespace); \
	kubectl -n "$$namespace" delete pvc --ignore-not-found \
		-l 'app.kubernetes.io/instance=opensearch,app.kubernetes.io/name=opensearch'
