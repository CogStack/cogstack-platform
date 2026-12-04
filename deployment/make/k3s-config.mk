# Kubernetes configuration

# Make treats the positional service as a second goal.
k3s_command := $(firstword $(filter k3s-load-auth k3s-delete-auth k3s-load-env k3s-load-certs,$(MAKECMDGOALS)))
ifneq ($(and $(k3s_command),$(word 2,$(MAKECMDGOALS))),)
k3s_services := all opensearch $(if $(filter k3s-load-env k3s-load-certs,$(k3s_command)),nginx,nifi opensearch-dashboards)
k3s_service := $(filter $(k3s_services),$(word 2,$(MAKECMDGOALS)))
ifneq ($(MAKECMDGOALS),$(k3s_command) $(k3s_service))
$(error Use make $(k3s_command) with one service from $(k3s_services))
endif
export SERVICE
$(k3s_command): override SERVICE := $(k3s_service)
.PHONY: $(k3s_service)
$(k3s_service): $(k3s_command)
	@:
endif

.PHONY: prepare

prepare: ## Render values and apply TLS, runtime, and auth resources for both stacks
	$(MAKE) helm-values-all
	$(MAKE) k3s-load-certs-all
	$(MAKE) k3s-load-env-all
	$(MAKE) k3s-load-auth-all

tls_targets := k3s-load-certs-all k3s-load-certs-nginx k3s-load-certs-opensearch
.PHONY: k3s-load-certs $(tls_targets)

k3s-load-certs: ## Apply TLS Secrets (make k3s-load-certs nginx, defaults to all)
	@$(cert_script) load

$(tls_targets):
	@$(cert_script) load $(@:k3s-load-certs-%=%)

.PHONY: k3s-load-auth k3s-load-auth-all k3s-load-auth-nifi k3s-load-auth-opensearch
.PHONY: k3s-load-auth-opensearch-dashboards

# Load Dashboards before OpenSearch so they share the service account password.
k3s-load-auth: ## Apply authentication Secrets (make k3s-load-auth nifi, defaults to all)
k3s-load-auth k3s-load-auth-all k3s-load-auth-nifi k3s-load-auth-opensearch k3s-load-auth-opensearch-dashboards:
	@set -e; \
	service=$(@:k3s-load-auth-%=%); \
	if [ "$$service" = k3s-load-auth ]; then service="$${SERVICE:-all}"; fi; \
	case "$$service" in \
		all) services="nifi opensearch-dashboards opensearch";; \
		nifi|opensearch|opensearch-dashboards) services="$$service";; \
		*) printf 'Set SERVICE to nifi, opensearch, opensearch-dashboards, or all.\n' >&2; exit 2;; \
	esac; \
	for service in $$services; do \
		case "$$service" in \
			nifi) bash scripts/security/load_nifi_auth.sh;; \
			*) bash scripts/security/load_opensearch_auth.sh "$$service";; \
		esac; \
	done

.PHONY: k3s-delete-auth k3s-delete-auth-all k3s-delete-auth-nifi
.PHONY: k3s-delete-auth-opensearch k3s-delete-auth-opensearch-dashboards

k3s-delete-auth: ## Delete authentication Secrets for a service (make k3s-delete-auth nifi)
	@service="$${SERVICE:-}"; \
	case "$$service" in \
		nifi|opensearch|opensearch-dashboards|all) $(MAKE) "k3s-delete-auth-$$service";; \
		*) printf 'Use make k3s-delete-auth with one service from all nifi opensearch opensearch-dashboards.\n' >&2; exit 2;; \
	esac

k3s-delete-auth-all: k3s-delete-auth-nifi k3s-delete-auth-opensearch k3s-delete-auth-opensearch-dashboards

k3s-delete-auth-nifi k3s-delete-auth-opensearch k3s-delete-auth-opensearch-dashboards:
	@set -e; \
	$(load_kube_namespace); \
	case "$(@:k3s-delete-auth-%=%)" in \
		nifi) secret=nifi-auth;; \
		opensearch) secret=opensearch-security-bootstrap;; \
		opensearch-dashboards) secret=dashboards-auth;; \
	esac; \
	kubectl -n "$$namespace" delete secret "$$secret" --ignore-not-found

.PHONY: k3s-load-env k3s-load-env-all k3s-load-env-nginx k3s-load-env-opensearch

k3s-load-env: ## Apply runtime ConfigMaps (make k3s-load-env nginx, defaults to all)
	@service="$${SERVICE:-all}"; \
	case "$$service" in \
		nginx|opensearch|all) $(MAKE) "k3s-load-env-$$service";; \
		*) printf 'Set SERVICE to nginx, opensearch, or all.\n' >&2; exit 2;; \
	esac

k3s-load-env-all: k3s-load-env-nginx k3s-load-env-opensearch

k3s-load-env-nginx k3s-load-env-opensearch:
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
