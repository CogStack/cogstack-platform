APP_NAME := NiFi
COMPOSE_ENV_FILE := $(or $(COGSTACK_NIFI_ENV_FILE),../env/nifi.env)
COMPOSE_MODES := dev prod
TLS_FILES := root/root-ca.pem nifi/nifi-{keystore,truststore}.jks nginx/tls.{crt,key}
EXTRA_TARGETS := load-env show-env build-image start-dev-build stop-all \
	delete-prod delete-dev delete-all delete-dev-volumes delete-dev-images

include ../../make/docker.mk

# Only the development stack needs these extra env files.
COMPOSE_DEV := docker compose --env-file "$(GENERAL_ENV_FILE)" \
	--env-file ../../../deployment/env/certificates.env \
	--env-file ../../../deployment/env/authentication.env \
	--env-file "$(COMPOSE_ENV_FILE)" \
	$(if $(wildcard .env),--env-file .env) \
	-f docker-compose.base.yml -f docker-compose.dev.yml

# Check the certificate mounts using the same env files as each start command.
.PHONY: check-tls-dev check-tls-prod
start-dev start-dev-build: check-tls-dev
start-prod: check-tls-prod

check-tls-dev:
	@$(call CHECK_TLS_FILES,$(COMPOSE_DEV))

check-tls-prod:
	@$(call CHECK_TLS_FILES,$(COMPOSE_PROD))

load-env: ## Load variables from export_env_vars.sh in a subshell
	@source ./export_env_vars.sh

show-env: ## Print sorted Compose environment variables
	@$(COMPOSE_DEFAULT) config --environment | sort

build-image: ## Build the local NiFi image without starting services
	@$(COMPOSE_DEV) build nifi

start-dev-build: ## Build and start the development stack
	@$(COMPOSE_DEV) up -d --build

# Default and production share the nifi project. Development uses nifi-dev.
stop-all: stop stop-dev ## Stop the default, production and development stacks

# Delete local resources

delete-dev: ## Stop and remove the development containers
	@$(COMPOSE_DEV) rm --force --stop nifi nifi-nginx

delete-prod: ## Stop and remove the default or production containers
	@$(COMPOSE_PROD) rm --force --stop nifi nifi-nginx

delete-all: delete-dev delete-prod ## Stop and remove all local NiFi and NGINX containers

delete-dev-volumes: delete-dev ## Remove development containers and delete their volume data
	@volumes="$$($(COMPOSE_DEV) config --format json | \
		jq -r '.volumes[]? | select(.external != true) | .name')" || exit $$?; \
	if [ -n "$$volumes" ]; then docker volume rm -f $$volumes; fi

delete-dev-images: ## Delete the development images
	@images="$$($(COMPOSE_DEV) config --images nifi nifi-nginx | sort -u)" || exit $$?; \
	if [ -n "$$images" ]; then \
		docker image rm -f $$images; \
	else \
		echo "No NiFi dev images found."; \
	fi
