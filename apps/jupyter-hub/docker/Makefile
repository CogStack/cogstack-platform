APP_NAME := JupyterHub
COMPOSE_ENV_FILE := $(or $(COGSTACK_JUPYTER_HUB_ENV_FILE),../env/jupyter-hub.env)
EXTRA_ENV_FILES = --env-file ../../nginx/env/nginx.env --env-file "$(AUTH_ENV_FILE)"
TLS_FILES := nginx/tls.{crt,key}
COMPOSE_MODES := dev prod
LOG_FLAGS := --tail 10000
SHOW_ENV_VARS := JUPYTER_HUB_DOCKER_IMAGE JUPYTER_HUB_SINGLEUSER_DOCKER_NOTEBOOK_IMAGE \
	NGINX_JUPYTER_HOST JUPYTERHUB_INTERNAL_PORT COGSTACK_DOCKER_NETWORK
CLEANUP_COMMANDS := delete down
EXTRA_TARGETS := start-dev-build stop-all health-check jupyter-generate-cookie-secret

include ../../make/docker.mk

start-dev start-dev-build start-prod: check-tls

health-check: ## Probe JupyterHub through NGINX
	@source ../../nginx/env/nginx.env && source "$(COMPOSE_ENV_FILE)" && \
	host="$$NGINX_JUPYTER_HOST:$$JUPYTERHUB_INTERNAL_PORT" && \
	curl -fsS --noproxy '*' --resolve "$$host:127.0.0.1" \
		--cacert "$${CURL_CA_BUNDLE:-$${SECURITY_DIR:-../../../deployment/security}/certificates/root/root-ca.pem}" \
		$(HEALTH_FLAGS) "https://$$host/hub/health"

jupyter-generate-cookie-secret: ## Generate or replace the JupyterHub cookie secret
	@../scripts/generate_cookie_secret.sh
