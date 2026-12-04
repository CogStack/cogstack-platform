# Certificates

cert_choices := k3s all root nifi nginx opensearch opensearch-nodes
delete_choices := all nifi opensearch nginx

# Make also sees a positional bundle as a goal.
cert_command := $(firstword $(filter cert delete-cert,$(MAKECMDGOALS)))
ifneq ($(cert_command),)
bundle_choices := $(if $(filter delete-cert,$(cert_command)),$(delete_choices),$(cert_choices))
cert_argument := $(filter $(bundle_choices),$(word 2,$(MAKECMDGOALS)))
cert_bundle := $(or $(cert_argument),$(if $(filter cert,$(cert_command)),k3s))
ifneq ($(origin CERT),undefined)
$(error Pass the bundle name after $(cert_command))
endif
ifneq ($(MAKECMDGOALS),$(strip $(cert_command) $(cert_argument)))
$(error Use make $(cert_command) with one bundle from $(bundle_choices))
endif
ifeq ($(cert_bundle),)
$(error Use make $(cert_command) with one bundle from $(bundle_choices))
endif
ifneq ($(cert_argument),)
.PHONY: $(cert_argument)
$(cert_argument): $(cert_command)
	@:
endif
endif

cert_targets := $(addprefix certs-,$(cert_choices)) certs-opensearch-shared
cert_script := bash scripts/security/certificates.sh

.PHONY: cert $(cert_targets) delete-cert

cert: $(addprefix certs-,$(cert_bundle)) ## Generate certificates (make cert nginx, defaults to k3s)

certs-k3s: certs-root
certs-all: certs-k3s
certs-opensearch: certs-opensearch-shared

$(cert_targets):
	@$(cert_script) $(@:certs-%=%)

delete-cert: ## Confirm deletion of a local certificate bundle (make delete-cert nginx)
	@$(cert_script) delete "$(cert_bundle)"
