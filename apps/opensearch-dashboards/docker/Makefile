APP_NAME := OpenSearch Dashboards
COMPOSE_ENV_FILE := ../env/opensearch-dashboards.env
EXTRA_ENV_FILES = --env-file "$(AUTH_ENV_FILE)" --env-file ../../opensearch/env/opensearch.env
COMPOSE_MODES := dev prod
UP_FLAGS := --wait
TLS_FILES := opensearch/es_kibana_client.pem opensearch/es_kibana_client.key root/root-ca.pem

include ../../make/docker.mk

start start-dev start-prod: ../env/dashboards-cookie.env
start-dev start-prod: check-tls

../env/dashboards-cookie.env:
	@umask 077; cookie=$$(openssl rand -hex 16) && printf 'COOKIE_PASS=%s\n' "$$cookie" > "$@"
