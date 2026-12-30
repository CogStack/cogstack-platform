# Allowed positional names and defaults.
cert_commands := cert delete-cert
cert_choices := k3s all root nifi nginx pgsql opensearch opensearch-nodes
cert_default := k3s
delete-cert_choices := all nifi opensearch nginx pgsql

k3s_commands := k3s-load-auth k3s-delete-auth k3s-load-env k3s-delete-env k3s-load-certs k3s-delete-volumes
# "all" prepares the NiFi and OpenSearch stacks. PostgreSQL is standalone.
k3s_stack_auth_services := nifi opensearch-dashboards opensearch
k3s-load-auth_choices := all $(k3s_stack_auth_services) pgsql
k3s-delete-auth_choices := $(k3s-load-auth_choices)
k3s-load-env_choices := all opensearch
k3s-delete-env_choices := $(k3s-load-env_choices)
k3s-load-certs_choices := all nginx nifi opensearch pgsql
k3s-delete-volumes_choices := opensearch nifi pgsql openbao medcat-trainer jupyter-hub cohorter hapi-fhir
k3s-load-auth_default := all
k3s-load-env_default := all
k3s-load-certs_default := all

chart_commands := install uninstall helm-values
helm_install_charts := $(patsubst charts/%/Chart.yaml,%,$(wildcard charts/*/Chart.yaml))
helm_values_charts := $(filter $(helm_install_charts), \
    $(patsubst charts/%/values.env.yaml,%,$(wildcard charts/*/values.env.yaml)))
helm_stacks := nifi-stack opensearch-stack
install_choices := all $(helm_stacks) $(helm_install_charts)
uninstall_choices := $(filter-out all,$(install_choices))
helm-values_choices := all $(helm_values_charts)
install_default := all
helm-values_default := all

# Make treats a positional name as a second goal.
argument_command := $(firstword $(filter $(cert_commands) $(k3s_commands) $(chart_commands),$(MAKECMDGOALS)))
ifneq ($(argument_command),)
argument_word := $(word 2,$(MAKECMDGOALS))
argument_choices := $($(argument_command)_choices)
argument_value := $(or $(argument_word),$($(argument_command)_default))
argument_usage := Use make $(argument_command) with one name from $(argument_choices)

# Reject old selectors before a command can use its default.
ifneq ($(filter $(cert_commands),$(argument_command)),)
legacy_selector := CERT
else ifneq ($(filter $(k3s_commands),$(argument_command)),)
legacy_selector := SERVICE
else
legacy_selector := CHART
endif
ifneq ($(origin $(legacy_selector)),undefined)
$(error Pass the name after $(argument_command))
endif

ifneq ($(MAKECMDGOALS),$(strip $(argument_command) $(argument_word)))
$(error $(argument_usage))
endif
ifeq ($(filter $(argument_choices),$(argument_value)),)
$(error $(argument_usage))
endif

override $(argument_command)_argument := $(argument_value)
ifneq ($(argument_word),)
.PHONY: $(argument_word)
$(argument_word): $(argument_command)
	@:
endif
endif
