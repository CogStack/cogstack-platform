APP_NAME := PostgreSQL
COMPOSE_ENV_FILE := ../env/pgsql.env
COMPOSE_MODES := dev prod
UP_FLAGS := --wait
EXTRA_TARGETS := cert

POSTGRES_AUTH_FILE ?= ../../../deployment/env/authentication.env
EXTRA_ENV_FILES := --env-file "$(POSTGRES_AUTH_FILE)"
CHECK_ENV := POSTGRES_INGEST_PASSWORD="$${POSTGRES_INGEST_PASSWORD:-check-config-placeholder}"

include ../../make/docker.mk

cert: ## Issue a PostgreSQL certificate using the CogStack CA
	@bash ../../../deployment/scripts/security/create_pgsql_cert.sh
