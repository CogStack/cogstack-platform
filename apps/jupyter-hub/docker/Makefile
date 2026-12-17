PROJECT = cogstack-jupyter-hub
CONTAINER_NAME = $(PROJECT)
CONTAINER_NAME_DEV= $(PROJECT)-dev
COMPOSE_BASE = docker-compose.base.yml
SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c

DC_START_CMD := up -d
DC_STOP_CMD := stop
DC_DOWN_CMD := down
DC_DELETE_CMD := rm --force --stop

define WITH_ENV
set -a && source ../export_env_vars.sh;
endef

.PHONY: help load-env show-env logs-dev logs health-check jupyter-generate-cookie-secret \
	start-dev start-dev-build start start-prod stop-dev stop-prod stop-all \
	delete-prod delete-dev delete-all check-config


# Utilities

load-env: ## Load environment variables for this recipe
	$(WITH_ENV) echo "Environment variables loaded."

show-env: ## Print JUPYTER environment variables
	${WITH_ENV} >/dev/null 2>&1; printenv | grep -E "^(JUPYTER)" | sort

check-config: ## Validate the default, dev and prod Compose configurations
	$(WITH_ENV) docker compose -f $(COMPOSE_BASE) -f docker-compose.yml config --quiet
	$(WITH_ENV) docker compose -f docker-compose.dev.yml config --quiet
	$(WITH_ENV) docker compose -f $(COMPOSE_BASE) -f docker-compose.prod.yml config --quiet

logs-dev: ## Follow the development container logs
	docker logs -f --tail 10000 ${CONTAINER_NAME_DEV}

logs: ## Follow the JupyterHub container logs
	docker logs -f --tail 10000 $(CONTAINER_NAME)

health-check: ## Probe JupyterHub through NGINX
	$(WITH_ENV) curl -fsS --noproxy '*' "https://jupyter.localhost:$${JUPYTERHUB_INTERNAL_PORT:-8888}/hub/health"

jupyter-generate-cookie-secret: ## Generate or replace the JupyterHub cookie secret (mode 0600)
	@../scripts/generate_cookie_secret.sh

help: ## List available targets and their descriptions
	@printf '%s\n' 'JupyterHub Docker commands'
	@awk -F ': ## ' ' \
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

# Start services

start-dev: ## Start the development stack in the background
	$(WITH_ENV) docker compose -f docker-compose.dev.yml $(DC_START_CMD)

start-dev-build: ## Build and start the development stack
	$(WITH_ENV) docker compose -f docker-compose.dev.yml ${DC_START_CMD} --build

start: ## Start the default stack in the background
	$(WITH_ENV) docker compose -f $(COMPOSE_BASE) -f docker-compose.yml $(DC_START_CMD)

start-prod: ## Start the production stack in the background
	$(WITH_ENV) docker compose -f $(COMPOSE_BASE) -f docker-compose.prod.yml $(DC_START_CMD)

# Stop services

stop-dev: ## Stop the development stack and remove its containers
	$(WITH_ENV) docker compose -f docker-compose.dev.yml ${DC_DOWN_CMD}

stop-prod: ## Stop the production stack and remove its containers
	$(WITH_ENV) docker compose -f $(COMPOSE_BASE) -f docker-compose.prod.yml ${DC_DOWN_CMD}

stop-all: ## Tear down services defined across the Compose configurations
	$(WITH_ENV) docker compose -f $(COMPOSE_BASE) -f docker-compose.dev.yml -f docker-compose.prod.yml -f docker-compose.yml ${DC_DOWN_CMD}

# Delete containers

delete-prod: ## Stop and remove the default or production Hub and NGINX containers
	$(WITH_ENV) docker compose -f $(COMPOSE_BASE) -f docker-compose.prod.yml $(DC_DELETE_CMD) $(CONTAINER_NAME) $(CONTAINER_NAME)-nginx

delete-dev: ## Stop and remove the development Hub and NGINX containers
	$(WITH_ENV) docker compose -f docker-compose.dev.yml $(DC_DELETE_CMD) $(CONTAINER_NAME_DEV) $(CONTAINER_NAME_DEV)-nginx

delete-all: ## Stop and remove all JupyterHub and NGINX containers
	$(WITH_ENV) docker compose -f $(COMPOSE_BASE) -f docker-compose.dev.yml -f docker-compose.prod.yml $(DC_DELETE_CMD) \
		$(CONTAINER_NAME) $(CONTAINER_NAME)-nginx $(CONTAINER_NAME_DEV) $(CONTAINER_NAME_DEV)-nginx
