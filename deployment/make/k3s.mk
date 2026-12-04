# Kubernetes configuration

.PHONY: prepare k3s-prepare-all

prepare: ## Render values and apply TLS, runtime, and auth resources for both stacks
	$(MAKE) helm-values-all
	$(MAKE) k3s-load-certs-all
	$(MAKE) k3s-load-env-all
	$(MAKE) k3s-load-auth-all

k3s-prepare-all: prepare

.PHONY: k3s-load-auth k3s-load-auth-all k3s-load-auth-nifi k3s-load-auth-opensearch
.PHONY: k3s-load-auth-opensearch-dashboards k3s-bootstrap-opensearch

# Load Dashboards before OpenSearch so they share the service account password.
k3s-load-auth: ## Apply authentication Secrets (SERVICE=all by default)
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

k3s-bootstrap-opensearch: k3s-load-auth-opensearch

.PHONY: k3s-delete-auth k3s-delete-auth-all k3s-delete-auth-nifi
.PHONY: k3s-delete-auth-opensearch k3s-delete-auth-opensearch-dashboards

k3s-delete-auth: ## Delete authentication Secrets for an explicit SERVICE
	@service="$${SERVICE:-}"; \
	case "$$service" in \
		nifi|opensearch|opensearch-dashboards|all) $(MAKE) "k3s-delete-auth-$$service";; \
		*) printf 'Set SERVICE to nifi, opensearch, opensearch-dashboards, or all.\n' >&2; exit 2;; \
	esac

k3s-delete-auth-all: k3s-delete-auth-nifi k3s-delete-auth-opensearch k3s-delete-auth-opensearch-dashboards

k3s-delete-auth-nifi k3s-delete-auth-opensearch k3s-delete-auth-opensearch-dashboards:
	@set -e; \
	. ./env/general.env; \
	namespace="$${KUBE_NAMESPACE:?Set KUBE_NAMESPACE in env/general.env}"; \
	case "$(@:k3s-delete-auth-%=%)" in \
		nifi) secret=nifi-auth;; \
		opensearch) secret=opensearch-security-bootstrap;; \
		opensearch-dashboards) secret=dashboards-auth;; \
	esac; \
	kubectl -n "$$namespace" delete secret "$$secret" --ignore-not-found

.PHONY: k3s-load-env k3s-load-env-all k3s-load-env-nginx k3s-load-env-opensearch

k3s-load-env: ## Apply NGINX and OpenSearch runtime ConfigMaps (SERVICE=all by default)
	@service="$${SERVICE:-all}"; \
	case "$$service" in \
		nginx|opensearch|all) $(MAKE) "k3s-load-env-$$service";; \
		*) printf 'Set SERVICE to nginx, opensearch, or all.\n' >&2; exit 2;; \
	esac

k3s-load-env-all: k3s-load-env-nginx k3s-load-env-opensearch

k3s-load-env-nginx k3s-load-env-opensearch:
	@set -eo pipefail; \
	. ./env/general.env; \
	namespace="$${KUBE_NAMESPACE:?Set KUBE_NAMESPACE in env/general.env}"; \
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
