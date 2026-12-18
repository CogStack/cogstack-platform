APP_NAME := NiFi
COMPOSE_ENV_FILE := $(or $(COGSTACK_NIFI_ENV_FILE),../env/nifi.env)
COMPOSE_MODES := dev prod
DEV_ENV_FILES := --env-file ../../../deployment/env/certificates.env \
	--env-file ../../../deployment/env/authentication.env
TLS_FILES := root/root-ca.pem nifi/nifi-{keystore,truststore}.jks nginx/tls.{crt,key}
SHOW_ENV_VARS := NIFI_IMAGE NIFI_LOCAL_DOCKER_IMAGE NIFI_INTERNAL_PORT \
	NIFI_INTERNAL_PORT_NGINX NIFI_OUTPUT_PORT
CLEANUP_COMMANDS := delete
DELETE_SERVICES := nifi nifi-nginx
EXTRA_TARGETS := start-dev-build stop-all build-image delete-dev-volumes delete-dev-images

include ../../make/docker.mk

# Check the certificate mounts using the same env files as each start command.
.PHONY: check-tls-dev check-tls-prod
start-dev start-dev-build: check-tls-dev
start-prod: check-tls-prod

check-tls-dev:
	@$(call CHECK_TLS_FILES,$(COMPOSE_DEV))

check-tls-prod:
	@$(call CHECK_TLS_FILES,$(COMPOSE_PROD))

build-image: ## Build the local NiFi image without starting services
	@$(COMPOSE_DEV) build nifi

delete-dev-volumes: delete-dev ## Remove development containers and delete their volume data
	@volumes="$$($(COMPOSE_DEV) config --format json | \
		jq -r '.volumes[]? | select(.external != true) | .name')" || exit $$?; \
	if [ -n "$$volumes" ]; then docker volume rm -f $$volumes; fi

delete-dev-images: ## Delete the NiFi development image and keep the shared proxy
	@image="$$($(COMPOSE_DEV) config --images nifi)" || exit $$?; \
	docker image rm -f "$$image"
