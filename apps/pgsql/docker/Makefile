.DEFAULT_GOAL := help

POSTGRES_AUTH_FILE ?= ../../../deployment/env/authentication.env
COMPOSE_DEFAULT := docker compose
COMPOSE_BASE := docker compose --env-file ../../../deployment/env/general.env \
	--env-file "$(POSTGRES_AUTH_FILE)" --env-file ../env/pgsql.env \
	-f docker-compose.base.yml
COMPOSE_DEV := $(COMPOSE_BASE) -f docker-compose.dev.yml
COMPOSE_PROD := $(COMPOSE_BASE) -f docker-compose.prod.yml

.PHONY: help cert check-config start start-dev start-prod stop stop-dev stop-prod

help:
	@printf '  %-28s %s\n' \
		'cert' 'Issue a PostgreSQL certificate using the CogStack CA' \
		'check-config' 'Validate all Compose configurations' \
		'start, start-dev, start-prod' 'Start PostgreSQL and wait for it to accept connections' \
		'stop, stop-dev, stop-prod' 'Stop PostgreSQL and retain its data'

cert:
	@bash ../../../deployment/scripts/security/create_pgsql_cert.sh

check-config:
	@$(COMPOSE_DEFAULT) config --quiet
	@$(COMPOSE_DEV) config --quiet
	@$(COMPOSE_PROD) config --quiet

start:
	@$(COMPOSE_DEFAULT) up -d --wait

start-dev:
	@$(COMPOSE_DEV) up -d --wait

start-prod:
	@$(COMPOSE_PROD) up -d --wait

stop:
	@$(COMPOSE_DEFAULT) stop

stop-dev:
	@$(COMPOSE_DEV) stop

stop-prod:
	@$(COMPOSE_PROD) stop
