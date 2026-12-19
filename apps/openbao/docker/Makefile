APP_NAME := OpenBao
COMPOSE_ENV_FILE := ../env/openbao.env
COMPOSE_MODES := prod
EXTRA_TARGETS := start-dev stop-dev logs-dev

# Only the persistent TLS server needs a separate port and certificate directory.
OPENBAO_HOST_PORT ?= 8201
OPENBAO_TLS_DIR ?= $(abspath ../local-server/tls)
COMPOSE_PROD_ENV := OPENBAO_HOST_PORT="$(OPENBAO_HOST_PORT)" OPENBAO_TLS_DIR="$(OPENBAO_TLS_DIR)"

include ../../make/docker.mk

# docker-compose.yml already includes the development overlay.
start-dev: start ## Start the in-memory OpenBao development server
stop-dev: stop ## Stop the development server
logs-dev: logs ## Follow the development server logs
