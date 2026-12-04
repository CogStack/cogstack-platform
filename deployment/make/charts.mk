# Helm values and releases

helm_values_charts := nifi nginx opensearch opensearch-dashboards
helm_install_charts := $(patsubst charts/%/Chart.yaml,%,$(wildcard charts/*/Chart.yaml))
helm_stacks := nifi-stack opensearch-stack
helm_values_targets := $(addprefix helm-values-,$(helm_values_charts))
helm_install_targets := $(addprefix helm-install-,$(helm_install_charts))

helm-values_choices := all $(helm_values_charts)
install_choices := all $(helm_stacks) $(helm_install_charts)
uninstall_choices := $(helm_stacks) $(helm_values_charts) jupyter-hub

# Make treats the positional chart name as a second goal.
chart_command := $(firstword $(filter helm-values install uninstall,$(MAKECMDGOALS)))
ifneq ($(chart_command),)
chart_argument := $(word 2,$(MAKECMDGOALS))
chart_name := $(or $(chart_argument),$(if $(filter-out uninstall,$(chart_command)),all))
chart_choices := $($(chart_command)_choices)
ifneq ($(origin CHART),undefined)
$(error Pass the chart name after $(chart_command))
endif
ifneq ($(MAKECMDGOALS),$(strip $(chart_command) $(chart_argument)))
$(error Use make $(chart_command) with one chart from $(chart_choices))
endif
ifeq ($(filter $(chart_choices),$(chart_name)),)
$(error Use make $(chart_command) with one chart from $(chart_choices))
endif
ifneq ($(chart_argument),)
.PHONY: $(chart_argument)
$(chart_argument): $(chart_command)
	@:
endif
endif

.PHONY: helm-values helm-values-all $(helm_values_targets)

helm-values: $(addprefix helm-values-,$(chart_name)) ## Render values (make helm-values nginx, defaults to all)

helm-values-all: $(helm_values_targets)

$(helm_values_targets):
	@bash scripts/utils/render_helm_values.sh "$(@:helm-values-%=%)"

.PHONY: install helm-install-all $(helm_install_targets) $(addprefix helm-install-,$(helm_stacks))

install: $(addprefix helm-install-,$(chart_name)) ## Install or upgrade (make install nifi-stack, defaults to all)

# Full installs apply both runtime ConfigMaps during preparation.
helm_install_prepared := 0

helm-install-all: prepare
	$(MAKE) helm-install-nifi-stack helm_install_prepared=1
	$(MAKE) helm-install-opensearch-stack helm_install_prepared=1 BOOTSTRAP_OPENSEARCH_SECURITY=0

ifneq ($(helm_install_prepared),1)
helm-install-nginx: k3s-load-env-nginx
helm-install-opensearch: k3s-load-env-opensearch
endif

$(helm_install_targets):
	@bash scripts/utils/helm_install.sh "$(@:helm-install-%=%)"

helm-install-nifi-stack: helm-install-nifi
	$(MAKE) helm-install-nginx

helm-install-opensearch-stack:
	@if [ "$${BOOTSTRAP_OPENSEARCH_SECURITY:-1}" = 1 ]; then \
		$(MAKE) k3s-load-auth-opensearch-dashboards && $(MAKE) k3s-load-auth-opensearch; \
	fi
	$(MAKE) helm-install-opensearch HELM_VALUES=
	$(MAKE) helm-install-opensearch-dashboards

.PHONY: uninstall helm-delete-opensearch-volumes

uninstall: ## Uninstall a chart or stack (make uninstall nifi-stack) and retain PVCs
	@set -e; \
	chart="$(chart_name)"; \
	case "$$chart" in \
		nifi-stack) releases=(cogstack-nginx cogstack-nifi);; \
		opensearch-stack) releases=(opensearch-dashboards opensearch);; \
		nifi|nginx) releases=("cogstack-$$chart");; \
		*) releases=("$$chart");; \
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
