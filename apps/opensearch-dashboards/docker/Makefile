APP_NAME := OpenSearch Dashboards
COMPOSE_ENV_FILE := ../env/opensearch-dashboards.env
COMPOSE_MODES := dev prod
UP_FLAGS := --wait
TLS_FILES := opensearch/es_kibana_client.pem opensearch/es_kibana_client.key root/root-ca.pem
CHECK_ENV := KIBANA_PASSWORD="$${KIBANA_PASSWORD:-check-config-placeholder}"

include ../../make/docker.mk

start-dev start-prod: check-tls
