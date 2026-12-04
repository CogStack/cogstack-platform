# Certificates

cert_choices := k3s all root nifi nginx opensearch opensearch-nodes
cert_choice := $(or $(strip $(CERT)),k3s)
selected_cert := $(if $(filter 1,$(words $(cert_choice))),$(filter $(cert_choices),$(cert_choice)))
cert_targets := $(addprefix certs-,$(cert_choices)) certs-opensearch-shared
tls_targets := k3s-load-certs-all k3s-load-certs-nginx k3s-load-certs-opensearch
cert_script := bash scripts/security/certificates.sh

.PHONY: certs $(cert_targets) delete-cert delete-certs-all k3s-load-certs $(tls_targets)

certs: $(addprefix certs-,$(selected_cert)) ## Generate certificates (CERT=k3s by default)
	$(if $(selected_cert),,$(error Set CERT to one of $(cert_choices)))

certs-k3s: certs-root
certs-all: certs-k3s
certs-opensearch: certs-opensearch-shared

$(cert_targets):
	@$(cert_script) $(@:certs-%=%)

# Make also sees the positional bundle as a goal.
ifneq ($(filter delete-cert,$(MAKECMDGOALS)),)
delete_bundles := all nifi opensearch nginx
delete_bundle := $(filter $(delete_bundles),$(word 2,$(MAKECMDGOALS)))
ifneq ($(filter-out delete-cert,$(MAKECMDGOALS)),$(delete_bundle))
$(error Usage: make delete-cert <all|nifi|opensearch|nginx>)
endif
.PHONY: $(delete_bundles)
$(delete_bundles):
	@:
endif

delete-cert: ## Confirm deletion of a local certificate bundle (make delete-cert nginx)
	@$(cert_script) delete $(delete_bundle)

delete-certs-all:
	@$(cert_script) delete all

k3s-load-certs: ## Apply NGINX and OpenSearch TLS Secrets (SERVICE=all by default)
	@$(cert_script) load

$(tls_targets):
	@$(cert_script) load $(@:k3s-load-certs-%=%)
