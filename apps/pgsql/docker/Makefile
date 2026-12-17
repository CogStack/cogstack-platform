SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

GENERAL_ENV_FILE := $(or $(COGSTACK_GENERAL_ENV_FILE),../../../deployment/env/general.env)
COMPOSE_ENV_FILE := ../env/pgsql.env
POSTGRES_AUTH_FILE ?= ../../../deployment/env/authentication.env
COMPOSE_DEFAULT := docker compose --env-file "$(GENERAL_ENV_FILE)" \
	--env-file "$(POSTGRES_AUTH_FILE)" --env-file "$(COMPOSE_ENV_FILE)" $(if $(wildcard .env),--env-file .env)
COMPOSE_BASE := $(COMPOSE_DEFAULT) -f docker-compose.base.yml
COMPOSE_DEV := $(COMPOSE_BASE) -f docker-compose.dev.yml
COMPOSE_PROD := $(COMPOSE_BASE) -f docker-compose.prod.yml

  # Check the configuration structure using a placeholder if needed.
POSTGRES_INGEST_PASSWORD_FALLBACK := $${POSTGRES_INGEST_PASSWORD:-check-config-placeholder}

.PHONY: help cert check-config start start-dev start-prod stop stop-dev stop-prod logs logs-dev

help: ## List available targets and their descriptions
	@printf '%s\n' 'PostgreSQL Docker commands'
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

cert: ## Issue a PostgreSQL certificate using the CogStack CA
	@bash ../../../deployment/scripts/security/create_pgsql_cert.sh

check-config: ## Validate the default, dev and prod Compose configurations
	@POSTGRES_INGEST_PASSWORD="$(POSTGRES_INGEST_PASSWORD_FALLBACK)" $(COMPOSE_DEFAULT) config --quiet
	@POSTGRES_INGEST_PASSWORD="$(POSTGRES_INGEST_PASSWORD_FALLBACK)" $(COMPOSE_DEV) config --quiet
	@POSTGRES_INGEST_PASSWORD="$(POSTGRES_INGEST_PASSWORD_FALLBACK)" $(COMPOSE_PROD) config --quiet

start: ## Start PostgreSQL and wait for it to accept connections
	@$(COMPOSE_DEFAULT) up -d --wait

start-dev: ## Start the PostgreSQL development stack and wait for it
	@$(COMPOSE_DEV) up -d --wait

start-prod: ## Start PostgreSQL on the shared CogStack network and wait for it
	@$(COMPOSE_PROD) up -d --wait

stop: ## Stop PostgreSQL and retain its data
	@$(COMPOSE_DEFAULT) stop

stop-dev: ## Stop PostgreSQL development and retain its data
	@$(COMPOSE_DEV) stop

stop-prod: ## Stop PostgreSQL production and retain its data
	@$(COMPOSE_PROD) stop

logs: ## Follow PostgreSQL logs
	@$(COMPOSE_DEFAULT) logs -f

logs-dev: ## Follow PostgreSQL development logs
	@$(COMPOSE_DEV) logs -f
