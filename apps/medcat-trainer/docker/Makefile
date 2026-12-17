SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

GENERAL_ENV_FILE := $(or $(COGSTACK_GENERAL_ENV_FILE),../../../deployment/env/general.env)
COMPOSE_ENV_FILE := ../env/medcat-trainer.env
COMPOSE_DEFAULT := docker compose --env-file "$(GENERAL_ENV_FILE)" \
	--env-file "$(COMPOSE_ENV_FILE)" $(if $(wildcard .env),--env-file .env)
COMPOSE_BASE := $(COMPOSE_DEFAULT) -f docker-compose.base.yml
COMPOSE_PROD := $(COMPOSE_BASE) -f docker-compose.prod.yml

.PHONY: help check-config start start-prod stop stop-prod logs

help: ## List available targets and their descriptions
	@printf '%s\n' 'MedCAT Trainer Docker commands'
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

check-config: ## Validate the default and prod Compose configurations
	@$(COMPOSE_DEFAULT) config --quiet
	@$(COMPOSE_PROD) config --quiet

start: ## Start MedCAT Trainer and wait for it to become healthy
	@$(COMPOSE_DEFAULT) up -d --wait

start-prod: ## Start MedCAT Trainer (base + prod) and wait for it to become healthy
	@$(COMPOSE_PROD) up -d --wait

stop: ## Stop MedCAT Trainer and retain its data
	@$(COMPOSE_DEFAULT) stop

stop-prod: ## Stop the prod MedCAT Trainer and retain its data
	@$(COMPOSE_PROD) stop

logs: ## Follow MedCAT Trainer logs
	@$(COMPOSE_DEFAULT) logs -f
