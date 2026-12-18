SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

# Set app options before including this file. The app's general env path takes
# precedence over the platform override, then falls back to the shared default.
GENERAL_ENV_FILE := $(or $(APP_GENERAL_ENV_FILE),$(COGSTACK_GENERAL_ENV_FILE),../../../deployment/env/general.env)

# Later env files override earlier ones. Keep the local .env last.
COMPOSE_DEFAULT := docker compose \
	--env-file "$(GENERAL_ENV_FILE)" \
	$(EXTRA_ENV_FILES) \
	--env-file "$(COMPOSE_ENV_FILE)" \
	$(if $(wildcard .env),--env-file .env)

# The default docker-compose.yml includes the base. Dev and prod select it
# explicitly so they can layer their own settings on top.
COMPOSE_BASE := $(COMPOSE_DEFAULT) -f docker-compose.base.yml

# Default stack
TARGETS := help check-config start stop logs

start: ## Start the default stack
	@$(COMPOSE_DEFAULT) up -d $(UP_FLAGS)

stop: ## Stop the default stack and retain its containers
	@$(COMPOSE_DEFAULT) stop

logs: ## Follow the default stack logs
	@$(COMPOSE_DEFAULT) logs -f $(LOG_FLAGS)

# Only expose modes listed by the app.
ifneq ($(filter dev,$(COMPOSE_MODES)),)
COMPOSE_DEV := $(COMPOSE_BASE) -f docker-compose.dev.yml
TARGETS += start-dev stop-dev logs-dev

start-dev: ## Start the development stack
	@$(COMPOSE_DEV) up -d $(UP_FLAGS)

stop-dev: ## Stop the development stack and retain its containers
	@$(COMPOSE_DEV) stop

logs-dev: ## Follow the development stack logs
	@$(COMPOSE_DEV) logs -f $(LOG_FLAGS)
endif

ifneq ($(filter prod,$(COMPOSE_MODES)),)
COMPOSE_PROD := $(COMPOSE_BASE) -f docker-compose.prod.yml
TARGETS += start-prod stop-prod

start-prod: ## Start the production stack
	@$(COMPOSE_PROD) up -d $(UP_FLAGS)

stop-prod: ## Stop the production stack and retain its containers
	@$(COMPOSE_PROD) stop
endif

# Validation only. CHECK_ENV can supply placeholders for required credentials.
check-config: ## Validate all supported Compose configurations
	@$(CHECK_ENV) $(COMPOSE_DEFAULT) config --quiet
ifdef COMPOSE_DEV
	@$(CHECK_ENV) $(COMPOSE_DEV) config --quiet
endif
ifdef COMPOSE_PROD
	@$(CHECK_ENV) $(COMPOSE_PROD) config --quiet
endif

ifdef TLS_FILES
TARGETS += check-tls

# $(1) is the Compose command for the stack being checked. Read its effective
# SECURITY_DIR so the check uses the same paths as the container mounts.
define CHECK_TLS_FILES
security_dir="$$($(CHECK_ENV) $(1) config --environment | sed -n 's/^SECURITY_DIR=//p')" || exit $$?; \
for cert in $(TLS_FILES); do \
	file="$${security_dir:-../../../deployment/security}/certificates/$$cert"; \
	if [ ! -f "$$file" ] || [ ! -r "$$file" ] || [ ! -s "$$file" ]; then \
		printf 'TLS file missing, empty, or unreadable: %s\n' "$$file" >&2; exit 1; \
	fi; \
done;
endef

check-tls: ## Check the TLS files mounted by Compose
	@$(call CHECK_TLS_FILES,$(COMPOSE_DEFAULT))

start: check-tls
endif

# Apps opt into this group by listing down, down-dev, down-prod and down-all
# in EXTRA_TARGETS. The default and production stacks share a project name.
ifneq ($(filter down,$(EXTRA_TARGETS)),)
down: ## Remove the default stack containers and managed networks
	@$(COMPOSE_DEFAULT) down

down-dev: ## Remove the development stack containers and managed networks
	@$(COMPOSE_DEV) down

down-prod: ## Remove the production stack containers
	@$(COMPOSE_PROD) down

down-all: down-dev down-prod ## Remove containers from all stacks
endif

# The source files contain recipes for every mode. Use the enabled target list
# for both .PHONY and help, and read the descriptions from the ## comments.
TARGETS += $(EXTRA_TARGETS)
.PHONY: $(TARGETS)

help: ## List available targets and their descriptions
	@printf '%s\n' '$(APP_NAME) Docker commands'
	@awk -F ':.*## ' -v targets="$(TARGETS)" ' \
		NF == 2 { descriptions[$$1] = $$2 } \
		END { \
			count = split(targets, names, " "); \
			for (i = 1; i <= count; i++) \
				if (length(names[i]) > width) width = length(names[i]); \
			for (i = 1; i <= count; i++) \
				printf "  %-*s  %s\n", width, names[i], descriptions[names[i]]; \
		}' $(MAKEFILE_LIST)
