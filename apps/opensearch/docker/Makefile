SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

GENERAL_ENV_FILE := $(or $(COGSTACK_GENERAL_ENV_FILE),../../../deployment/env/general.env)
COMPOSE_ENV_FILE := ../env/opensearch.env
COMPOSE_DEFAULT := docker compose --env-file "$(GENERAL_ENV_FILE)" \
	--env-file "$(COMPOSE_ENV_FILE)" $(if $(wildcard .env),--env-file .env)
COMPOSE_BASE := $(COMPOSE_DEFAULT) -f docker-compose.base.yml
COMPOSE_DEV := $(COMPOSE_BASE) -f docker-compose.dev.yml
COMPOSE_PROD := $(COMPOSE_BASE) -f docker-compose.prod.yml

define CHECK_TLS_FILES
security_dir="$$($(COMPOSE_DEFAULT) config --environment | sed -n 's/^SECURITY_DIR=//p')" || exit $$?; \
for cert in opensearch/opensearch-shared.crt opensearch/opensearch-shared.key root/root-ca.pem; do \
	file="$${security_dir:-../../../deployment/security}/certificates/$$cert"; \
	if [ ! -f "$$file" ] || [ ! -r "$$file" ] || [ ! -s "$$file" ]; then \
		printf 'TLS file missing, empty, or unreadable: %s\n' "$$file" >&2; exit 1; \
	fi; \
done;
endef

.PHONY: help check-config check-tls start start-dev start-prod stop stop-dev stop-prod logs logs-dev

help: ## List available targets and their descriptions
	@printf '%s\n' 'OpenSearch Docker commands'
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
	@$(COMPOSE_DEFAULT) config --quiet
	@$(COMPOSE_DEV) config --quiet
	@$(COMPOSE_PROD) config --quiet

check-tls: ## Check the TLS files bind-mounted by the Compose configuration
	@$(CHECK_TLS_FILES)

start: check-tls ## Start OpenSearch and wait for it to become healthy
	@$(COMPOSE_DEFAULT) up -d --wait

start-dev: check-tls ## Start OpenSearch against the dev stack and wait for it
	@$(COMPOSE_DEV) up -d --wait

start-prod: check-tls ## Start OpenSearch (base + prod) and wait for it to become healthy
	@$(COMPOSE_PROD) up -d --wait

stop: ## Stop OpenSearch and retain its data
	@$(COMPOSE_DEFAULT) stop

stop-dev: ## Stop the dev OpenSearch and retain its data
	@$(COMPOSE_DEV) stop

stop-prod: ## Stop the prod OpenSearch and retain its data
	@$(COMPOSE_PROD) stop

logs: ## Follow OpenSearch logs
	@$(COMPOSE_DEFAULT) logs -f

logs-dev: ## Follow the dev OpenSearch logs
	@$(COMPOSE_DEV) logs -f
