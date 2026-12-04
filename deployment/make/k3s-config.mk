# Kubernetes configuration

k3s_auth_services := nifi opensearch-dashboards opensearch
k3s_runtime_services := nginx opensearch

# Make treats the positional service as a second goal.
k3s_command := $(firstword $(filter k3s-load-auth k3s-delete-auth k3s-load-env k3s-load-certs,$(MAKECMDGOALS)))
ifneq ($(k3s_command),)
k3s_services := all $(if $(filter k3s-load-env k3s-load-certs,$(k3s_command)),$(k3s_runtime_services),$(k3s_auth_services))
k3s_argument := $(filter $(k3s_services),$(word 2,$(MAKECMDGOALS)))
k3s_service := $(or $(k3s_argument),$(if $(filter-out k3s-delete-auth,$(k3s_command)),all))
ifneq ($(origin SERVICE),undefined)
$(error Pass the service name after $(k3s_command))
endif
ifneq ($(MAKECMDGOALS),$(strip $(k3s_command) $(k3s_argument)))
$(error Use make $(k3s_command) with one service from $(k3s_services))
endif
ifeq ($(k3s_service),)
$(error Use make $(k3s_command) with one service from $(k3s_services))
endif
ifneq ($(k3s_argument),)
.PHONY: $(k3s_argument)
$(k3s_argument): $(k3s_command)
	@:
endif
endif

.PHONY: prepare

prepare: ## Render values and apply TLS, runtime, and auth resources for both stacks
	$(MAKE) helm-values-all
	$(MAKE) k3s-load-certs-all
	$(MAKE) k3s-load-env-all
	$(MAKE) k3s-load-auth-all

tls_targets := $(addprefix k3s-load-certs-,all $(k3s_runtime_services))
.PHONY: k3s-load-certs $(tls_targets)

k3s-load-certs: $(addprefix k3s-load-certs-,$(k3s_service)) ## Apply TLS Secrets (make k3s-load-certs nginx, defaults to all)

$(tls_targets):
	@$(cert_script) load $(@:k3s-load-certs-%=%)

auth_targets := $(addprefix k3s-load-auth-,all $(k3s_auth_services))
.PHONY: k3s-load-auth $(auth_targets)

k3s-load-auth: $(addprefix k3s-load-auth-,$(k3s_service)) ## Apply authentication Secrets (make k3s-load-auth nifi, defaults to all)

# Load Dashboards before OpenSearch so they share the service account password.
$(auth_targets):
	@set -e; \
	services=$(@:k3s-load-auth-%=%); \
	if [ "$$services" = all ]; then services="$(k3s_auth_services)"; fi; \
	for service in $$services; do \
		case "$$service" in \
			nifi) bash scripts/security/load_nifi_auth.sh;; \
			*) bash scripts/security/load_opensearch_auth.sh "$$service";; \
		esac; \
	done

.PHONY: k3s-delete-auth

k3s-delete-auth: ## Delete authentication Secrets for a service (make k3s-delete-auth nifi)
	@set -e; \
	$(load_kube_namespace); \
	case "$(k3s_service)" in \
		nifi) secrets=(nifi-auth);; \
		opensearch) secrets=(opensearch-security-bootstrap);; \
		opensearch-dashboards) secrets=(dashboards-auth);; \
		all) secrets=(nifi-auth opensearch-security-bootstrap dashboards-auth);; \
	esac; \
	kubectl -n "$$namespace" delete secret "$${secrets[@]}" --ignore-not-found

env_targets := $(addprefix k3s-load-env-,$(k3s_runtime_services))
.PHONY: k3s-load-env k3s-load-env-all $(env_targets)

k3s-load-env: $(addprefix k3s-load-env-,$(k3s_service)) ## Apply runtime ConfigMaps (make k3s-load-env nginx, defaults to all)

k3s-load-env-all: $(env_targets)

$(env_targets):
	@set -eo pipefail; \
	$(load_kube_namespace); \
	service=$(@:k3s-load-env-%=%); \
	env_file="./env/$$service.env"; \
	if [[ "$$service" == opensearch || -f "$$env_file" ]]; then . "$$env_file"; fi; \
	args=(); \
	case "$$service" in \
		nginx) args+=("--from-literal=NGINX_NIFI_SERVER_NAME=$${NGINX_NIFI_SERVER_NAME:-_}");; \
		opensearch) args+=("--from-literal=OPENSEARCH_LOG_LEVEL=$${OPENSEARCH_LOG_LEVEL:-INFO}");; \
	esac; \
	kubectl -n "$$namespace" create configmap "$$service-env" "$${args[@]}" --dry-run=client -o yaml | \
		kubectl -n "$$namespace" apply --server-side --field-manager=cogstack-env -f -
