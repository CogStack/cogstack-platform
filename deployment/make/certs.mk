# Certificates

cert_targets := $(addprefix certs-,$(cert_choices)) certs-opensearch-shared
cert_script := bash scripts/security/certificates.sh

.PHONY: cert $(cert_targets) delete-cert

cert: $(addprefix certs-,$(cert_argument)) ## Generate certificates (make cert nginx or make cert pgsql, defaults to k3s)

certs-k3s: certs-root
certs-all: certs-k3s
certs-opensearch: certs-opensearch-shared

$(cert_targets):
	@$(cert_script) $(@:certs-%=%)

delete-cert: ## Confirm deletion of a local certificate bundle (make delete-cert nginx)
	@$(cert_script) delete "$(delete-cert_argument)"
