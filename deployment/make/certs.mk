# Certificates

.PHONY: certs certs-all certs-k3s certs-root certs-nifi certs-nginx
.PHONY: certs-opensearch certs-opensearch-shared certs-opensearch-nodes delete-certs-all

load_certificates_env = set -e; set -a; if [ -f ./env/certificates.env ]; then . ./env/certificates.env; fi; set +a
load_certificates_cluster_env = set -e; . ./env/general.env; export CLUSTER_DOMAIN; \
	namespace="$${KUBE_NAMESPACE:?Set KUBE_NAMESPACE in env/general.env}"

certs: ## Generate certificates (CERT=k3s by default)
	@cert="$${CERT:-k3s}"; \
	case "$$cert" in \
		k3s|all|root|nifi|nginx|opensearch|opensearch-nodes) $(MAKE) "certs-$$cert";; \
		*) printf 'Set CERT to k3s, all, root, nifi, nginx, opensearch, or opensearch-nodes.\n' >&2; exit 2;; \
	esac

certs-k3s: certs-root
	$(MAKE) certs-nginx
	@$(load_certificates_cluster_env); \
	$(MAKE) certs-opensearch-shared KUBE_NAMESPACE="$$namespace"

certs-all: certs-k3s
	@$(load_certificates_cluster_env); \
	$(MAKE) certs-nifi KUBE_NAMESPACE="$$namespace"
	@$(load_certificates_env); \
	OPENSEARCH_DASHBOARDS_DNS_NAMES="$${OPENSEARCH_DASHBOARDS_DNS_NAMES:-localhost}" \
		bash scripts/security/create_opensearch_client_admin_certs.sh

certs-root:
	@$(load_certificates_env); \
	bash scripts/security/create_root_ca_cert.sh

certs-nifi:
	bash scripts/security/create_nifi_certs.sh

certs-nginx:
	@$(load_certificates_env); \
	bash scripts/security/create_nginx_certs.sh

certs-opensearch: certs-opensearch-shared
	@$(load_certificates_env); \
	bash scripts/security/create_opensearch_client_admin_certs.sh --admin-only

certs-opensearch-shared:
	@$(load_certificates_env); \
	service=opensearch-cluster-master; \
	service_dns="$$service.$${KUBE_NAMESPACE:-search}.svc"; \
	$(MAKE) certs-opensearch-nodes NODES=opensearch-shared \
		OPENSEARCH_NODE_DNS_NAMES="$${OPENSEARCH_NODE_DNS_NAMES:-localhost,$$service,$$service_dns,$$service_dns.$${CLUSTER_DOMAIN:-cluster.local}}"

certs-opensearch-nodes:
	@$(load_certificates_env); \
	read -r -a nodes <<< "$$NODES"; \
	bash scripts/security/create_opensearch_node_cert.sh "$${nodes[@]}"

delete-certs-all: ## Delete generated local TLS certificates, keys, and stores
	@set -e; \
	certs="$${SECURITY_DIR:-security}/certificates"; \
	if [ -L "$$certs" ]; then printf 'Certificate directory is a symlink: %s\n' "$$certs" >&2; exit 1; fi; \
	[ -d "$$certs" ] || exit 0; \
	CDPATH= cd -- "$$certs"; \
	find -P . -maxdepth 2 \( -type f -o -type l \) \
		\( -path './root/*' -o -path './nifi/*' -o -path './nginx/*' -o -path './opensearch/*' \) \
		\( -name '*.crt' -o -name '*.pem' -o -name '*.key' -o -name '*.csr' -o -name '*.p12' -o -name '*.jks' \) -delete

.PHONY: k3s-load-certs k3s-load-certs-all k3s-load-certs-nginx k3s-load-certs-opensearch

k3s-load-certs: ## Apply NGINX and OpenSearch TLS Secrets (SERVICE=all by default)
k3s-load-certs k3s-load-certs-all k3s-load-certs-nginx k3s-load-certs-opensearch:
	@set -eo pipefail; \
	service=$(@:k3s-load-certs-%=%); \
	if [ "$$service" = k3s-load-certs ]; then service="$${SERVICE:-all}"; fi; \
	case "$$service" in \
		all) services="nginx opensearch";; \
		nginx|opensearch) services="$$service";; \
		*) printf 'Set SERVICE to nginx, opensearch, or all.\n' >&2; exit 2;; \
	esac; \
	. ./env/general.env; \
	if [ -f ./env/certificates.env ]; then . ./env/certificates.env; fi; \
	namespace="$${KUBE_NAMESPACE:?Set KUBE_NAMESPACE in env/general.env}"; \
	certs="$${SECURITY_DIR:-security}/certificates"; \
	manifests=(); \
	for service in $$services; do \
		case "$$service" in \
			nginx) secret=(tls nginx-tls \
				--cert="$$certs/nginx/tls.crt" --key="$$certs/nginx/tls.key");; \
			opensearch) secret=(generic opensearch-node-tls \
				--from-file="node.crt=$$certs/opensearch/opensearch-shared.crt" \
				--from-file="node.key=$$certs/opensearch/opensearch-shared.key" \
				--from-file="ca.crt=$$certs/opensearch/elastic-stack-ca.crt.pem");; \
		esac; \
		manifest=$$(kubectl -n "$$namespace" create secret "$${secret[@]}" --dry-run=client -o yaml); \
		manifests+=("$$manifest"); \
	done; \
	printf -- '---\n%s\n' "$${manifests[@]}" | \
		kubectl -n "$$namespace" apply --server-side --field-manager=cogstack-certificates -f -
