# Certificates

cert_choices := k3s all root nifi nginx opensearch opensearch-nodes
delete_choices := all nifi opensearch nginx

# Make also sees a positional bundle as a goal.
cert_command := $(firstword $(filter cert delete-cert,$(MAKECMDGOALS)))
cert_command := $(or $(cert_command),$(filter certs,$(firstword $(MAKECMDGOALS))))
ifneq ($(cert_command),)
bundle_choices := $(if $(filter delete-cert,$(cert_command)),$(delete_choices),$(cert_choices))
cert_bundle := $(filter $(bundle_choices),$(word 2,$(MAKECMDGOALS)))
ifneq ($(filter-out $(cert_command),$(MAKECMDGOALS)),$(cert_bundle))
$(error Use make $(cert_command) with one bundle from $(bundle_choices))
endif
.PHONY: $(bundle_choices)
$(bundle_choices):
	@:
endif

cert_choice := $(or $(cert_bundle),$(strip $(CERT)),k3s)
selected_cert := $(if $(filter 1,$(words $(cert_choice))),$(filter $(cert_choices),$(cert_choice)))
cert_targets := $(addprefix certs-,$(cert_choices)) certs-opensearch-shared
tls_targets := k3s-load-certs-all k3s-load-certs-nginx k3s-load-certs-opensearch
cert_script := bash scripts/security/certificates.sh

.PHONY: cert certs $(cert_targets) delete-cert delete-certs-all k3s-load-certs $(tls_targets)

cert: $(addprefix certs-,$(selected_cert)) ## Generate certificates (make cert nginx, defaults to k3s)
	$(if $(selected_cert),,$(error Set CERT to one of $(cert_choices)))

certs: cert

certs-k3s: certs-root
certs-all: certs-k3s
certs-opensearch: certs-opensearch-shared

$(cert_targets):
	@$(cert_script) $(@:certs-%=%)

delete-cert: ## Confirm deletion of a local certificate bundle (make delete-cert nginx)
	@$(cert_script) delete $(cert_bundle)

delete-certs-all:
	@$(cert_script) delete all

k3s-load-certs: ## Apply NGINX and OpenSearch TLS Secrets (SERVICE=all by default)
	@$(cert_script) load

$(tls_targets):
	@$(cert_script) load $(@:k3s-load-certs-%=%)
