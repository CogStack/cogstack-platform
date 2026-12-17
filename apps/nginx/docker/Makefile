SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

GENERAL_ENV_FILE := $(or $(COGSTACK_GENERAL_ENV_FILE),../../../deployment/env/general.env)
COMPOSE_ENV_FILE := ../env/nginx.env
COMPOSE_DEFAULT := docker compose --env-file "$(GENERAL_ENV_FILE)" \
	--env-file "$(COMPOSE_ENV_FILE)" $(if $(wildcard .env),--env-file .env)

.PHONY: help check-config start stop logs

help: ## List available targets and their descriptions
	@printf '%s\n' 'NGINX Docker commands'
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

check-config: ## Validate the Compose configuration
	@$(COMPOSE_DEFAULT) config --quiet

start: ## Build and start the gateway and wait for it
	@$(COMPOSE_DEFAULT) up -d --wait

stop: ## Stop the gateway and retain its container
	@$(COMPOSE_DEFAULT) stop

logs: ## Follow the gateway logs
	@$(COMPOSE_DEFAULT) logs -f
