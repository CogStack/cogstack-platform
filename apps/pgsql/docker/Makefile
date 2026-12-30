APP_NAME := PostgreSQL
COMPOSE_ENV_FILE := ../env/pgsql.env
COMPOSE_MODES := dev prod
UP_FLAGS := --wait
EXTRA_TARGETS := cert

EXTRA_ENV_FILES = --env-file "$(AUTH_ENV_FILE)"

include ../../make/docker.mk

# External volumes survive docker compose down --volumes.
.PHONY: data-volume
start start-dev start-prod: data-volume
volume_compose := $(COMPOSE_DEFAULT)
start-dev: volume_compose := $(COMPOSE_DEV)
start-prod: volume_compose := $(COMPOSE_PROD)
data-volume:
	@volume=$$($(volume_compose) config --format json | jq -er '.volumes.data.name') && \
		docker volume create "$$volume" >/dev/null

cert: ## Issue a PostgreSQL certificate using the CogStack CA
	@bash ../../../deployment/scripts/security/create_pgsql_cert.sh
