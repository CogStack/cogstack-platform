APP_NAME := OCR Service
COMPOSE_ENV_FILE := $(or $(COGSTACK_OCR_SERVICE_ENV_FILE),../env/ocr-service.env)
COMPOSE_MODES := dev prod
LOG_FLAGS := --tail 10000
ENABLE_DOWN := yes
EXTRA_TARGETS := show-env health-check build start-dev-build stop-all logs-text logs-text-dev

include ../../make/docker.mk

show-env: ## Show the OCR Service image and ports
	@$(COMPOSE_DEFAULT) config --environment | grep -E \
		'^OCR_SERVICE_(DOCKER_IMAGE|PORT|EXTERNAL_PORT|TEXT_ONLY_EXTERNAL_PORT)=' | sort

health-check: ## Probe both OCR Service health endpoints
	@ports="$$($(COMPOSE_DEFAULT) config --format json | jq -er '[.services["ocr-service"].ports[0].published, .services["ocr-service-text-only"].ports[0].published] | @tsv')" || exit $$?; \
	read -r port text_port <<< "$$ports"; \
	curl -fsSL "http://localhost:$$port/api/health" | jq && \
	curl -fsSL "http://localhost:$$text_port/api/health" | jq

build: ## Build and run the development stack in the foreground
	@$(COMPOSE_DEV) up --build

start-dev-build: ## Build and start the development stack
	@$(COMPOSE_DEV) up -d --build

# Default and production share the ocr-service project. Development uses ocr-service-dev.
stop-all: stop stop-dev ## Stop the default, production and development stacks

logs-text: ## Follow the text-only service logs
	@$(COMPOSE_DEFAULT) logs -f $(LOG_FLAGS) ocr-service-text-only

logs-text-dev: ## Follow the development text-only service logs
	@$(COMPOSE_DEV) logs -f $(LOG_FLAGS) ocr-service-text-only
