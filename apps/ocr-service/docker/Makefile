APP_NAME := OCR Service
COMPOSE_ENV_FILE := $(or $(COGSTACK_OCR_SERVICE_ENV_FILE),../env/ocr-service.env)
COMPOSE_MODES := dev prod
LOG_FLAGS := --tail 10000
SHOW_ENV_VARS := OCR_SERVICE_DOCKER_IMAGE OCR_SERVICE_PORT \
	OCR_SERVICE_EXTERNAL_PORT OCR_SERVICE_TEXT_ONLY_EXTERNAL_PORT
CLEANUP_COMMANDS := down
EXTRA_TARGETS := start-dev-build stop-all health-check build logs-text logs-text-dev

include ../../make/docker.mk

health-check: ## Probe both OCR Service health endpoints
	@source "$(COMPOSE_ENV_FILE)" && \
	curl -fsSL $(HEALTH_FLAGS) "http://localhost:$$OCR_SERVICE_EXTERNAL_PORT/api/health" | jq -e . && \
	curl -fsSL $(HEALTH_FLAGS) "http://localhost:$$OCR_SERVICE_TEXT_ONLY_EXTERNAL_PORT/api/health" | jq -e .

build: ## Build and run the development stack in the foreground
	@$(COMPOSE_DEV) up --build

logs-text: ## Follow the text-only service logs
	@$(COMPOSE_DEFAULT) logs -f $(LOG_FLAGS) ocr-service-text-only

logs-text-dev: ## Follow the development text-only service logs
	@$(COMPOSE_DEV) logs -f $(LOG_FLAGS) ocr-service-text-only
