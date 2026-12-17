SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

GENERAL_ENV_FILE := $(or $(COGSTACK_GENERAL_ENV_FILE),../../../deployment/env/general.env)
COMPOSE_ENV_FILE := ../env/openbao.env
COMPOSE_DEFAULT := docker compose --env-file "$(GENERAL_ENV_FILE)" \
	--env-file "$(COMPOSE_ENV_FILE)" $(if $(wildcard .env),--env-file .env)
COMPOSE_BASE := $(COMPOSE_DEFAULT) -f docker-compose.base.yml

OPENBAO_HOST_PORT ?= 8201
OPENBAO_TLS_DIR ?= $(abspath ../local-server/tls)
COMPOSE_PROD := OPENBAO_HOST_PORT="$(OPENBAO_HOST_PORT)" OPENBAO_TLS_DIR="$(OPENBAO_TLS_DIR)" \
	$(COMPOSE_BASE) -f docker-compose.prod.yml

.PHONY: help check-config start start-dev start-prod stop stop-dev stop-prod logs logs-dev logs-prod

help: ## List available targets and their descriptions
	@printf '%s\n' 'OpenBao Docker commands'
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

check-config: ## Validate the dev and persistent server Compose configurations
	@$(COMPOSE_DEFAULT) config --quiet
	@$(COMPOSE_PROD) config --quiet

start: ## Start the in-memory OpenBao development server
	@$(COMPOSE_DEFAULT) up -d

start-dev: start ## Start the in-memory OpenBao development server

start-prod: ## Start the persistent OpenBao TLS server
	@$(COMPOSE_PROD) up -d

stop: ## Stop the development server and retain its container
	@$(COMPOSE_DEFAULT) stop

stop-dev: stop ## Stop the development server

stop-prod: ## Stop the persistent server and retain its data
	@$(COMPOSE_PROD) stop

logs: ## Follow the development server logs
	@$(COMPOSE_DEFAULT) logs -f

logs-dev: logs ## Follow the development server logs

logs-prod: ## Follow the persistent server logs
	@$(COMPOSE_PROD) logs -f
