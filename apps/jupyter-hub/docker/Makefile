APP_NAME := JupyterHub
APP_GENERAL_ENV_FILE := $(JUPYTERHUB_ENV_FILE_PATH_GENERAL)
COMPOSE_ENV_FILE := $(or $(JUPYTERHUB_ENV_FILE_PATH_CONFIG),../env/jupyter.env)
COMPOSE_MODES := dev prod
LOG_FLAGS := --tail 10000
EXTRA_TARGETS := load-env show-env health-check jupyter-generate-cookie-secret \
	start-dev-build stop-all down down-dev down-prod down-all delete-prod delete-dev delete-all

include ../../make/docker.mk

load-env: ## Load environment variables for this recipe
	set -a; source ../export_env_vars.sh || exit $$?; echo "Environment variables loaded."

show-env: ## Print JupyterHub environment variables
	@$(COMPOSE_DEFAULT) config --environment | grep -E '^JUPYTER' | sort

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
