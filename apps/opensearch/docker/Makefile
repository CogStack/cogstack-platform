APP_NAME := OpenSearch
COMPOSE_ENV_FILE := ../env/opensearch.env
COMPOSE_MODES := dev prod
UP_FLAGS := --wait
TLS_FILES := opensearch/opensearch-shared.crt opensearch/opensearch-shared.key root/root-ca.pem

include ../../make/docker.mk

start-dev start-prod: check-tls
