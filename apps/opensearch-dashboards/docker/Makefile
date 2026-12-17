SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

GENERAL_ENV_FILE := ../../../deployment/env/general.env
COMPOSE_ENV_FILE := ../env/opensearch-dashboards.env
COMPOSE_DEFAULT := docker compose
COMPOSE_BASE := docker compose --env-file $(GENERAL_ENV_FILE) --env-file $(COMPOSE_ENV_FILE) -f docker-compose.base.yml
COMPOSE_DEV := $(COMPOSE_BASE) -f docker-compose.dev.yml
COMPOSE_PROD := $(COMPOSE_BASE) -f docker-compose.prod.yml

  # The prod overlay requires KIBANA_PASSWORD; fall back to a placeholder so
  # `check-config` validates the configuration structure on a fresh checkout.
  # `start`/`start-prod` keep the strict requirement from the Compose file.
KIBANA_PASSWORD_FALLBACK := $${KIBANA_PASSWORD:-check-config-placeholder}

  # The Compose files declare `cognet` as an external network named after
  # COGSTACK_DOCKER_NETWORK (cogstack-net, created by the OpenSearch stack).
  # Create it on demand so `make start*` works standalone.
define ENSURE_NETWORK
docker network inspect $(1) >/dev/null 2>&1 || docker network create $(1) >/dev/null
endef

define CHECK_TLS_FILES
for cert in opensearch/es_kibana_client.pem opensearch/es_kibana_client.key root/root-ca.pem; do \
	file="$${SECURITY_DIR:-../../../deployment/security}/certificates/$$cert"; \
	if [ ! -f "$$file" ] || [ ! -r "$$file" ] || [ ! -s "$$file" ]; then \
		printf 'TLS file missing, empty, or unreadable: %s\n' "$$file" >&2; exit 1; \
	fi; \
done;
endef

.PHONY: help check-config check-tls start start-dev start-prod stop stop-dev stop-prod logs logs-dev

help: ## List available targets and their descriptions
	@printf '%s\n' 'OpenSearch Dashboards Docker commands'
	@awk -F ':.*## ' ' \
		/^# / { labels[++count] = substr($$0, 3); next } \
		NF == 2 && $$1 ~ /^[[:alnum:]_-]+$$/ { \
			labels[++count] = $$1; descriptions[count] = $$2; \
			if (length($$1) > width) width = length($$1); \
		} \
		END { \
			for (i = 1; i <= count; i++) { \
				if (i in descriptions) printf "  %-*s  %s\n", width, labels[i], descriptions[i]; \
				else printf "\n%s\n", labels[i]; \
			} \
		}' $(MAKEFILE_LIST)

check-config: ## Validate the default, dev and prod Compose configurations
	@KIBANA_PASSWORD="$(KIBANA_PASSWORD_FALLBACK)" $(COMPOSE_DEFAULT) config --quiet
	@KIBANA_PASSWORD="$(KIBANA_PASSWORD_FALLBACK)" $(COMPOSE_DEV) config --quiet
	@KIBANA_PASSWORD="$(KIBANA_PASSWORD_FALLBACK)" $(COMPOSE_PROD) config --quiet

check-tls: ## Check the TLS files bind-mounted by the Compose configuration
	@$(CHECK_TLS_FILES)

start: check-tls ## Start OpenSearch Dashboards (base + prod) and wait for it
	@$(call ENSURE_NETWORK,cogstack-net)
	@$(COMPOSE_DEFAULT) up -d --wait

start-dev: check-tls ## Start OpenSearch Dashboards against the OpenSearch dev stack
	@$(call ENSURE_NETWORK,cogstack-net)
	@$(COMPOSE_DEV) up -d --wait

start-prod: check-tls ## Start OpenSearch Dashboards (base + prod) and wait for it
	@$(call ENSURE_NETWORK,cogstack-net)
	@$(COMPOSE_PROD) up -d --wait

stop: ## Stop OpenSearch Dashboards and retain its data
	@$(COMPOSE_DEFAULT) stop

stop-dev: ## Stop the dev OpenSearch Dashboards and retain its data
	@$(COMPOSE_DEV) stop

stop-prod: ## Stop the prod OpenSearch Dashboards and retain its data
	@$(COMPOSE_PROD) stop

logs: ## Follow OpenSearch Dashboards logs
	@$(COMPOSE_DEFAULT) logs -f

logs-dev: ## Follow the dev OpenSearch Dashboards logs
	@$(COMPOSE_DEV) logs -f