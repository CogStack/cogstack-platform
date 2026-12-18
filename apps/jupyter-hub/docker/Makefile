APP_NAME := JupyterHub
COMPOSE_ENV_FILE := $(or $(COGSTACK_JUPYTER_HUB_ENV_FILE),../env/jupyter-hub.env)
COMPOSE_MODES := dev prod
LOG_FLAGS := --tail 10000
ENABLE_DOWN := yes
EXTRA_TARGETS := show-env health-check jupyter-generate-cookie-secret \
	start-dev-build stop-all delete-prod delete-dev delete-all

include ../../make/docker.mk

show-env: ## Show JupyterHub images and network settings
	@$(COMPOSE_DEFAULT) config --environment | grep \
		-e '^JUPYTER_HUB_DOCKER_IMAGE=' -e '^JUPYTER_HUB_SINGLEUSER_DOCKER_NOTEBOOK_IMAGE=' \
		-e '^JUPYTERHUB_INTERNAL_PORT=' -e '^COGSTACK_DOCKER_NETWORK=' | sort

health-check: ## Probe JupyterHub through NGINX
	@port="$$($(COMPOSE_DEFAULT) config --environment | sed -n 's/^JUPYTERHUB_INTERNAL_PORT=//p')" || exit $$?; \
	curl -fsS --noproxy '*' "https://jupyter.localhost:$${port:-8888}/hub/health"

jupyter-generate-cookie-secret: ## Generate or replace the JupyterHub cookie secret
	@../scripts/generate_cookie_secret.sh

start-dev-build: ## Build and start the development stack
	@$(COMPOSE_DEV) up -d --build

# Default and production share the jupyter-hub project. Development uses jupyter-hub-dev.
stop-all: stop stop-dev ## Stop the default, production and development stacks

delete-prod: ## Stop and remove the default or production containers
	@$(COMPOSE_PROD) rm --force --stop

delete-dev: ## Stop and remove the development containers
	@$(COMPOSE_DEV) rm --force --stop

delete-all: delete-dev delete-prod ## Stop and remove all JupyterHub containers
