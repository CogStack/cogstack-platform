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
	@set -e; \
	service=$(@:helm-values-%=%); \
	env_file="./env/$$service.env"; \
	set -a; \
	if [ "$$service" = nginx ]; then \
		: "$${NGINX_DOCKER_CPU_MIN:=1}" "$${NGINX_DOCKER_CPU_MAX:=1}" "$${NGINX_DOCKER_RAM:=512M}"; \
		if [ -f "$$env_file" ] && [ -f ./env/nifi.env ]; then . ./env/nifi.env; fi; \
		[ -f "$$env_file" ] || env_file=./env/nifi.env; \
	fi; \
	. "$$env_file"; \
	set +a; \
	case "$$service" in \
		nifi) \
			node_setting=NIFI_K3S_WHITELIST; \
			export NIFI_K3S_ALLOWED_NODES='[]'; \
			export NIFI_K3S_FLOWFILE_VOLUME_SIZE="$${NIFI_K3S_FLOWFILE_VOLUME_SIZE:-20Gi}"; \
			export NIFI_K3S_CONTENT_VOLUME_SIZE="$${NIFI_K3S_CONTENT_VOLUME_SIZE:-100Gi}"; \
			export NIFI_K3S_PROVENANCE_VOLUME_SIZE="$${NIFI_K3S_PROVENANCE_VOLUME_SIZE:-50Gi}"; \
			export NIFI_K3S_DATABASE_VOLUME_SIZE="$${NIFI_K3S_DATABASE_VOLUME_SIZE:-5Gi}"; \
			export NIFI_K3S_STATE_VOLUME_SIZE="$${NIFI_K3S_STATE_VOLUME_SIZE:-5Gi}"; \
			export NIFI_K3S_CONF_VOLUME_SIZE="$${NIFI_K3S_CONF_VOLUME_SIZE:-5Gi}"; \
			export NIFI_K3S_STORAGE_CLASS_YAML=null; \
			if [ -n "$${NIFI_K3S_STORAGE_CLASS:-}" ]; then \
				printf -v NIFI_K3S_STORAGE_CLASS_YAML '"%s"' "$$NIFI_K3S_STORAGE_CLASS"; \
			fi;; \
		opensearch) \
			node_setting=OPENSEARCH_K3S_BLACKLIST; \
			export OPENSEARCH_K3S_NODE_AFFINITY='{}'; \
			export OPENSEARCH_K3S_VOLUME_SIZE="$${OPENSEARCH_K3S_VOLUME_SIZE:-8Gi}";; \
		*) node_setting=;; \
	esac; \
	if [ -n "$$node_setting" ]; then \
		node_list="$${!node_setting}"; \
		IFS=$$' ,\t' read -r -a nodes <<< "$${node_list//$$'\n'/ }"; \
		if (( $${#nodes[@]} )); then \
			node_label='[a-z0-9]([a-z0-9-]*[a-z0-9])?'; \
			for node in "$${nodes[@]}"; do \
				if [[ $${#node} -gt 253 || ! "$$node" =~ ^$$node_label([.]$$node_label)*$$ ]]; then \
					printf 'Invalid Kubernetes node name in %s: %s\n' "$$node_setting" "$$node" >&2; \
					exit 1; \
				fi; \
			done; \
			if [ "$$service" = nifi ]; then \
				printf -v names '"%s",' "$${nodes[@]}"; \
				NIFI_K3S_ALLOWED_NODES="[$${names%,}]"; \
			else \
				printf -v fields '{key: metadata.name, operator: NotIn, values: ["%s"]},' "$${nodes[@]}"; \
				OPENSEARCH_K3S_NODE_AFFINITY="{requiredDuringSchedulingIgnoredDuringExecution: {nodeSelectorTerms: [{matchFields: [$${fields%,}]}]}}"; \
			fi; \
		fi; \
	fi; \
	chart="charts/$$service"; \
	template="$$chart/values.env.yaml"; \
	variables=$$(envsubst --variables "$$(cat "$$template")"); \
	for name in $$variables; do \
		if [ "$$name" = OPENSEARCH_K3S_STORAGE_CLASS ]; then continue; fi; \
		value="$${!name:?Set $$name in $$env_file before rendering}"; \
		if [[ "$$name" == *_DOCKER_RAM && "$$value" =~ ^([0-9]+([.][0-9]+)?)([kmgtp])[bB]?$$ ]]; then \
			unit=$$(printf '%s' "$${BASH_REMATCH[3]}" | tr kmgtp KMGTP); \
			export "$$name=$${BASH_REMATCH[1]}$${unit}i"; \
		fi; \
	done; \
	tmp=$$(mktemp -d "$$chart/.values.XXXXXX"); \
	trap 'rm -rf -- "$$tmp"' EXIT; \
	envsubst < "$$template" > "$$tmp/values.yaml"; \
	mv -- "$$tmp/values.yaml" "$$chart/values.yaml"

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
	. ./env/general.env; \
	namespace="$${KUBE_NAMESPACE:?Set KUBE_NAMESPACE in env/general.env}"; \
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
	. ./env/general.env; \
	namespace="$${KUBE_NAMESPACE:?Set KUBE_NAMESPACE in env/general.env}"; \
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
	. ./env/general.env; \
	namespace="$${KUBE_NAMESPACE:?Set KUBE_NAMESPACE in env/general.env}"; \
	kubectl -n "$$namespace" delete pvc --ignore-not-found \
		-l 'app.kubernetes.io/instance=opensearch,app.kubernetes.io/name=opensearch'
