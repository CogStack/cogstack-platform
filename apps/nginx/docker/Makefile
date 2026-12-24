APP_NAME := NGINX
COMPOSE_ENV_FILE := ../env/nginx.env
UP_FLAGS := --wait

# Match the Helm gateway's loopback health port.
gateway_port := $(or $(NGINX_GATEWAY_PORT),$(shell . "$(COMPOSE_ENV_FILE)" && echo "$$NGINX_GATEWAY_PORT"))
export NGINX_HEALTH_PORT ?= $(if $(filter 8080,$(gateway_port)),8081,8080)

include ../../make/docker.mk
