SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

GENERAL_ENV_FILE := $(or $(COGSTACK_GENERAL_ENV_FILE),../../../deployment/env/general.env)
COMPOSE_ENV_FILE := $(or $(COGSTACK_NIFI_ENV_FILE),../env/nifi.env)
COMPOSE_DEFAULT := docker compose --env-file "$(GENERAL_ENV_FILE)" \
	--env-file "$(COMPOSE_ENV_FILE)" $(if $(wildcard .env),--env-file .env)
COMPOSE_BASE := $(COMPOSE_DEFAULT) -f docker-compose.base.yml
COMPOSE_DEV := docker compose --env-file "$(GENERAL_ENV_FILE)" \
	--env-file ../../../deployment/env/certificates.env \
	--env-file ../../../deployment/env/authentication.env \
	--env-file "$(COMPOSE_ENV_FILE)" \
	$(if $(wildcard .env),--env-file .env) \
	-f docker-compose.base.yml -f docker-compose.dev.yml
COMPOSE_PROD := $(COMPOSE_BASE) -f docker-compose.prod.yml

define WITH_ENV
source ./export_env_vars.sh || exit $$?;
endef

define CHECK_TLS_FILES
for cert in root/root-ca.pem nifi/nifi-{keystore,truststore}.jks nginx/tls.{crt,key}; do \
	file="$${SECURITY_DIR:-../../../deployment/security}/certificates/$$cert"; \
	if [ ! -f "$$file" ] || [ ! -r "$$file" ] || [ ! -s "$$file" ]; then \
		printf 'TLS file missing, empty, or unreadable: %s\n' "$$file" >&2; exit 1; \
	fi; \
done;
endef

WITH_START = $(WITH_ENV) $(CHECK_TLS_FILES)

.PHONY: help load-env show-env check-config check-tls build-image \
	start start-dev start-dev-build start-prod stop stop-dev stop-prod stop-all \
	logs logs-dev delete-prod delete-dev delete-all delete-dev-volumes delete-dev-images

# Utilities

help: ## List available targets and their descriptions
	@printf '%s\n' 'NiFi Docker commands'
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

load-env: ## Load variables from export_env_vars.sh in a subshell
	$(WITH_ENV) echo "Environment variables loaded."

show-env: ## Print sorted environment variables after loading export_env_vars.sh
	${WITH_ENV} >/dev/null 2>&1; printenv | sort

check-config: ## Validate the default, dev and prod Compose configurations
	@$(WITH_ENV) $(COMPOSE_DEFAULT) config --quiet
	@$(WITH_ENV) $(COMPOSE_DEV) config --quiet
	@$(WITH_ENV) $(COMPOSE_PROD) config --quiet

check-tls: ## Check the TLS files required by NiFi and NGINX
	@$(WITH_ENV) $(CHECK_TLS_FILES)

build-image: ## Build the local NiFi image without starting services
	$(WITH_ENV) docker build \
		--build-arg NIFI_VERSION="$${NIFI_VERSION:-2.13.0}" \
		--build-arg NIFI_BASE_IMAGE \
		--build-arg NIFI_UID="$${COGSTACK_LOCAL_UID:-1000}" \
		--build-arg NIFI_GID="$${COGSTACK_LOCAL_GID:-1000}" \
		--tag "$${NIFI_LOCAL_DOCKER_IMAGE:-cogstacksystems/nifi:local}" \
		--file ../Dockerfile \
		..

# Start services

start: ## Start the default NiFi and NGINX stack
	$(WITH_START) $(COMPOSE_DEFAULT) up -d

start-dev: ## Start NiFi and NGINX with local builds
	$(WITH_START) $(COMPOSE_DEV) up -d nifi nifi-nginx

start-dev-build: ## Build and start the development stack
	$(WITH_START) $(COMPOSE_DEV) up -d --build nifi nifi-nginx

start-prod: ## Start the published NiFi and NGINX images on cogstack-net
	$(WITH_START) $(COMPOSE_PROD) up -d

# Stop services

stop: ## Stop the default NiFi and NGINX stack and retain its containers
	@$(WITH_ENV) $(COMPOSE_DEFAULT) stop

stop-dev: ## Stop the NiFi dev services
	@$(WITH_ENV) $(COMPOSE_DEV) stop

stop-prod: ## Stop the NiFi prod services
	@$(WITH_ENV) $(COMPOSE_PROD) stop

stop-all: stop stop-dev ## Stop the default, production and development stacks

# Logs

logs: ## Follow NiFi and NGINX logs
	@$(WITH_ENV) $(COMPOSE_DEFAULT) logs -f

logs-dev: ## Follow the development stack logs
	@$(WITH_ENV) $(COMPOSE_DEV) logs -f

# Delete local resources

delete-dev: ## Stop and remove the development containers
	@$(WITH_ENV) $(COMPOSE_DEV) rm --force --stop nifi nifi-nginx

delete-prod: ## Stop and remove the default or production containers
	@$(WITH_ENV) $(COMPOSE_PROD) rm --force --stop nifi nifi-nginx

delete-all: delete-dev delete-prod ## Stop and remove all local NiFi and NGINX containers

delete-dev-volumes: delete-dev ## Remove development containers and delete their volume data
	@$(WITH_ENV) volumes="$$($(COMPOSE_DEV) config --format json | \
		jq -r '.volumes[]? | select(.external != true) | .name')" || exit $$?; \
	if [ -n "$$volumes" ]; then docker volume rm -f $$volumes; fi

delete-dev-images: ## Delete the development images
	$(WITH_ENV) images="$$($(COMPOSE_DEV) config --images nifi nifi-nginx | sort -u)" || exit $$?; \
	if [ -n "$$images" ]; then \
		docker image rm -f $$images; \
	else \
		echo "No NiFi dev images found."; \
	fi
