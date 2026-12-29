APP_NAME := JupyterHub
COMPOSE_ENV_FILE := $(or $(COGSTACK_JUPYTER_HUB_ENV_FILE),../env/jupyter-hub.env)
EXTRA_ENV_FILES = --env-file "$(AUTH_ENV_FILE)"
COMPOSE_MODES := dev prod
LOG_FLAGS := --tail 10000
SHOW_ENV_VARS := JUPYTER_HUB_DOCKER_IMAGE JUPYTER_HUB_SINGLEUSER_DOCKER_NOTEBOOK_IMAGE \
	JUPYTERHUB_INTERNAL_PORT COGSTACK_DOCKER_NETWORK
CLEANUP_COMMANDS := delete down
EXTRA_TARGETS := start-dev-build stop-all health-check jupyter-generate-cookie-secret

include ../../make/docker.mk

health-check: ## Probe JupyterHub through NGINX
	@source "$(COMPOSE_ENV_FILE)" && \
	curl -fsS --noproxy '*' $(HEALTH_FLAGS) "https://jupyter.localhost:$$JUPYTERHUB_INTERNAL_PORT/hub/health"

jupyter-generate-cookie-secret: ## Generate or replace the JupyterHub cookie secret
	@../scripts/generate_cookie_secret.sh
