APP_NAME := OCR Service
COMPOSE_ENV_FILE := $(or $(COGSTACK_OCR_SERVICE_ENV_FILE),../env/ocr-service.env)
COMPOSE_MODES := dev prod
LOG_FLAGS := --tail 10000
SHOW_ENV_VARS := OCR_SERVICE_DOCKER_IMAGE OCR_SERVICE_PORT OCR_SERVICE_EXTERNAL_PORT
CLEANUP_COMMANDS := down
EXTRA_TARGETS := start-dev-build stop-all health-check build

include ../../make/docker.mk

health-check: ## Probe the OCR Service health endpoint
	@source "$(COMPOSE_ENV_FILE)" && \
	curl -fsSL $(HEALTH_FLAGS) "http://localhost:$$OCR_SERVICE_EXTERNAL_PORT/api/health" | jq -e .

build: ## Build and run the development stack in the foreground
	@$(COMPOSE_DEV) up --build
