SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

GENERAL_ENV_FILE := $(or $(JUPYTERHUB_ENV_FILE_PATH_GENERAL),$(COGSTACK_GENERAL_ENV_FILE),../../../deployment/env/general.env)
COMPOSE_ENV_FILE := $(or $(JUPYTERHUB_ENV_FILE_PATH_CONFIG),../env/jupyter.env)
COMPOSE_DEFAULT := docker compose --env-file "$(GENERAL_ENV_FILE)" \
	--env-file "$(COMPOSE_ENV_FILE)" $(if $(wildcard .env),--env-file .env)
COMPOSE_BASE := $(COMPOSE_DEFAULT) -f docker-compose.base.yml
COMPOSE_DEV := $(COMPOSE_BASE) -f docker-compose.dev.yml
COMPOSE_PROD := $(COMPOSE_BASE) -f docker-compose.prod.yml

define WITH_ENV
set -a; source ../export_env_vars.sh || exit $$?;
endef

.PHONY: help check-config load-env show-env health-check jupyter-generate-cookie-secret \
	start start-dev start-dev-build start-prod stop stop-dev stop-prod stop-all \
	logs logs-dev down down-dev down-prod down-all delete-prod delete-dev delete-all

help: ## List available targets and their descriptions
	@printf '%s\n' 'JupyterHub Docker commands'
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

# Utilities

check-config: ## Validate the default, dev and prod Compose configurations
	@$(COMPOSE_DEFAULT) config --quiet
	@$(COMPOSE_DEV) config --quiet
	@$(COMPOSE_PROD) config --quiet

load-env: ## Load environment variables for this recipe
	$(WITH_ENV) echo "Environment variables loaded."

show-env: ## Print JupyterHub environment variables
	@$(COMPOSE_DEFAULT) config --environment | grep -E '^JUPYTER' | sort

health-check: ## Probe JupyterHub through NGINX
	@port="$$($(COMPOSE_DEFAULT) config --environment | sed -n 's/^JUPYTERHUB_INTERNAL_PORT=//p')" || exit $$?; \
	curl -fsS --noproxy '*' "https://jupyter.localhost:$${port:-8888}/hub/health"

jupyter-generate-cookie-secret: ## Generate or replace the JupyterHub cookie secret
	@../scripts/generate_cookie_secret.sh

# Start services

start: ## Start the default stack in the background
	@$(COMPOSE_DEFAULT) up -d

start-dev: ## Start the development stack in the background
	@$(COMPOSE_DEV) up -d

start-dev-build: ## Build and start the development stack
	@$(COMPOSE_DEV) up -d --build

start-prod: ## Start the production stack in the background
	@$(COMPOSE_PROD) up -d

# Stop services

stop: ## Stop the default stack and retain its containers
	@$(COMPOSE_DEFAULT) stop

stop-dev: ## Stop the development stack and retain its containers
	@$(COMPOSE_DEV) stop

stop-prod: ## Stop the production stack and retain its containers
	@$(COMPOSE_PROD) stop

stop-all: stop stop-dev ## Stop the default, production and development stacks

# Logs

logs: ## Follow the JupyterHub stack logs
	@$(COMPOSE_DEFAULT) logs -f --tail 10000

logs-dev: ## Follow the development stack logs
	@$(COMPOSE_DEV) logs -f --tail 10000

# Remove containers

down: ## Remove the default stack containers and managed networks
	@$(COMPOSE_DEFAULT) down

down-dev: ## Remove the development stack containers and managed networks
	@$(COMPOSE_DEV) down

down-prod: ## Remove the production stack containers
	@$(COMPOSE_PROD) down

down-all: down-dev down-prod ## Remove containers from all stacks

delete-prod: ## Stop and remove the default or production containers
	@$(COMPOSE_PROD) rm --force --stop

delete-dev: ## Stop and remove the development containers
	@$(COMPOSE_DEV) rm --force --stop

delete-all: delete-dev delete-prod ## Stop and remove all JupyterHub containers
