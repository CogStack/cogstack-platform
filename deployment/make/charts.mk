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
	@set -e; \
	$(load_kube_namespace); \
	chart="charts/$${CHART:?Set CHART to a directory under deployment/charts}"; \
	release="$$CHART"; \
	args=(); \
	case "$$CHART" in \
		nifi|nginx) release="cogstack-$$CHART";; \
		opensearch|opensearch-dashboards) \
			helm repo add opensearch https://opensearch-project.github.io/helm-charts/; \
			helm dependency build "$$chart";; \
		jupyter-hub) \
			build_dir=$$(mktemp -d "$${TMPDIR:-/tmp}/cogstack-jupyter-hub.XXXXXX"); \
			trap 'rm -rf -- "$$build_dir"' EXIT; \
			cp -R "$$chart" "$$build_dir/"; \
			chart="$$build_dir/$$CHART"; \
			chmod -R u+w "$$chart"; \
			helm repo add jupyterhub https://hub.jupyter.org/helm-chart/; \
			helm dependency build "$$chart";; \
	esac; \
	if [ "$$CHART" = opensearch ]; then \
		args+=(--set-file "opensearch.config.opensearch\\.yml=$$chart/config/opensearch.yml"); \
	fi; \
	if [ -n "$${HELM_VALUES:-}" ]; then args+=(-f "$$HELM_VALUES"); fi; \
	helm upgrade --install "$$release" "$$chart" -n "$$namespace" \
		--wait --timeout "$${HELM_TIMEOUT:-10m}" "$${args[@]}"

helm-install-all: prepare
	$(MAKE) helm-install-nifi-stack
	$(MAKE) helm-install-opensearch-stack BOOTSTRAP_OPENSEARCH_SECURITY=0

helm-install-nginx: k3s-load-env-nginx
helm-install-opensearch: k3s-load-env-opensearch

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

.PHONY: uninstall helm-uninstall-nifi helm-uninstall-nginx helm-uninstall-nifi-stack
.PHONY: helm-uninstall-opensearch helm-uninstall-opensearch-dashboards helm-uninstall-opensearch-stack
.PHONY: helm-uninstall-jupyter-hub
.PHONY: helm-delete-opensearch-volumes

uninstall: ## Uninstall an explicit CHART or stack and retain NiFi and OpenSearch PVCs
	@chart="$${CHART:?Set CHART to a chart or stack listed in deployment/README.md}"; \
	case "$$chart" in \
		nifi-stack|opensearch-stack|nifi|nginx|opensearch|opensearch-dashboards|jupyter-hub) \
			$(MAKE) "helm-uninstall-$$chart";; \
		*) printf 'Unknown chart or stack %s. See deployment/README.md for uninstall options.\n' "$$chart" >&2; exit 2;; \
	esac

helm-uninstall-nifi helm-uninstall-nginx helm-uninstall-opensearch \
helm-uninstall-opensearch-dashboards helm-uninstall-jupyter-hub:
	@set -e; \
	$(load_kube_namespace); \
	release=$(@:helm-uninstall-%=%); \
	case "$$release" in nifi|nginx) release="cogstack-$$release";; esac; \
	helm uninstall "$$release" -n "$$namespace" --ignore-not-found \
		--cascade foreground --wait --timeout "$${HELM_TIMEOUT:-10m}"

helm-uninstall-nifi-stack: helm-uninstall-nginx
	$(MAKE) helm-uninstall-nifi

helm-uninstall-opensearch-stack: helm-uninstall-opensearch-dashboards
	$(MAKE) helm-uninstall-opensearch

helm-delete-opensearch-volumes: ## Delete OpenSearch data PVCs after uninstalling
	@set -e; \
	$(load_kube_namespace); \
	kubectl -n "$$namespace" delete pvc --ignore-not-found \
		-l 'app.kubernetes.io/instance=opensearch,app.kubernetes.io/name=opensearch'
