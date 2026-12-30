# Kubernetes configuration

.PHONY: prepare

prepare: ## Render values and apply TLS, runtime, and auth resources for both stacks
	$(MAKE) helm-values-all
	$(MAKE) k3s-load-certs-all
	$(MAKE) k3s-load-env-all
	$(MAKE) k3s-load-auth-all

tls_targets := $(addprefix k3s-load-certs-,$(k3s-load-certs_choices))
.PHONY: k3s-load-certs $(tls_targets)

k3s-load-certs: $(addprefix k3s-load-certs-,$(k3s-load-certs_argument)) ## Apply TLS Secrets (make k3s-load-certs nginx, defaults to all)

$(tls_targets):
	@$(cert_script) load $(@:k3s-load-certs-%=%)

auth_targets := $(addprefix k3s-load-auth-,$(k3s-load-auth_choices))
.PHONY: k3s-load-auth $(auth_targets)

k3s-load-auth: $(addprefix k3s-load-auth-,$(k3s-load-auth_argument)) ## Apply authentication Secrets (make k3s-load-auth nifi, defaults to all)

# Load Dashboards before OpenSearch so they share the service account password.
$(auth_targets):
	@set -e; \
	services=$(@:k3s-load-auth-%=%); \
	if [ "$$services" = all ]; then services="$(k3s_stack_auth_services)"; fi; \
	for service in $$services; do \
		case "$$service" in \
			nifi|pgsql) bash "scripts/security/load_$${service}_auth.sh";; \
			*) bash scripts/security/load_opensearch_auth.sh "$$service";; \
		esac; \
	done

.PHONY: k3s-delete-auth

k3s-delete-auth: ## Delete authentication Secrets for a service (make k3s-delete-auth nifi)
	@set -e; \
	$(load_kube_namespace); \
	case "$(k3s-delete-auth_argument)" in \
		nifi) secrets=(nifi-auth);; \
		pgsql) secrets=(pgsql-auth);; \
		opensearch) secrets=(opensearch-security-bootstrap);; \
		opensearch-dashboards) secrets=(dashboards-auth);; \
		all) secrets=(nifi-auth opensearch-security-bootstrap dashboards-auth);; \
	esac; \
	kubectl -n "$$namespace" delete secret "$${secrets[@]}" --ignore-not-found

.PHONY: k3s-load-env k3s-load-env-all k3s-load-env-opensearch

k3s-load-env: $(addprefix k3s-load-env-,$(k3s-load-env_argument)) ## Apply the OpenSearch runtime ConfigMap

k3s-load-env-all: k3s-load-env-opensearch

k3s-load-env-opensearch:
	@set -eo pipefail; \
	$(load_kube_namespace); \
	. ./env/opensearch.env; \
	kubectl -n "$$namespace" create configmap opensearch-env \
		--from-literal="OPENSEARCH_LOG_LEVEL=$${OPENSEARCH_LOG_LEVEL:-INFO}" --dry-run=client -o yaml | \
		kubectl -n "$$namespace" apply --server-side --field-manager=cogstack-env -f -

.PHONY: k3s-delete-env k3s-delete-env-all k3s-delete-env-opensearch

k3s-delete-env: $(addprefix k3s-delete-env-,$(k3s-delete-env_argument)) ## Delete runtime ConfigMaps (make k3s-delete-env opensearch or all)

k3s-delete-env-all: k3s-delete-env-opensearch

k3s-delete-env-opensearch:
	@set -e; \
	$(load_kube_namespace); \
	kubectl -n "$$namespace" delete configmap opensearch-env --ignore-not-found

.PHONY: k3s-delete-volumes

k3s-delete-volumes: ## Delete a service's PVCs after uninstalling (make k3s-delete-volumes opensearch)
	@set -e; \
	$(load_kube_namespace); \
	service="$(k3s-delete-volumes_argument)"; \
	case "$$service" in \
		nifi) claims=(-l app=cogstack-nifi);; \
		hapi-fhir) claims=(hapi-fhir-db hapi-fhir-opensearch);; \
		medcat-trainer|jupyter-hub|cohorter) claims=(-l "app.kubernetes.io/instance=$$service");; \
		*) claims=(-l "app.kubernetes.io/instance=$$service,app.kubernetes.io/name=$$service");; \
	esac; \
	kubectl -n "$$namespace" delete pvc --ignore-not-found "$${claims[@]}"
