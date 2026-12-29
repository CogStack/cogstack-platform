APP_NAME := PostgreSQL
COMPOSE_ENV_FILE := ../env/pgsql.env
COMPOSE_MODES := dev prod
UP_FLAGS := --wait
EXTRA_TARGETS := cert

EXTRA_ENV_FILES = --env-file "$(AUTH_ENV_FILE)"

include ../../make/docker.mk

cert: ## Issue a PostgreSQL certificate using the CogStack CA
	@bash ../../../deployment/scripts/security/create_pgsql_cert.sh
