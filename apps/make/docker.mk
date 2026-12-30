SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

# Load general settings first and the app's settings last. Development can
# insert extra env files without affecting the default or production stack.
GENERAL_ENV_FILE := $(or $(COGSTACK_GENERAL_ENV_FILE),../../../deployment/env/general.env)
AUTH_ENV_FILE := $(or $(COGSTACK_AUTH_ENV_FILE),../../../deployment/env/authentication.env)
COMPOSE_COMMON := docker compose --env-file "$(GENERAL_ENV_FILE)" $(EXTRA_ENV_FILES)
APP_ENV_FLAG := --env-file "$(COMPOSE_ENV_FILE)"
COMPOSE_DEFAULT := $(COMPOSE_COMMON) $(APP_ENV_FLAG)

# Default stack
TARGETS := help check-config start stop logs

start: ## Start the default stack
	@$(COMPOSE_DEFAULT) up -d $(UP_FLAGS)

stop: ## Stop the default stack and retain its containers
	@$(COMPOSE_DEFAULT) stop

logs: ## Follow the default stack logs
	@$(COMPOSE_DEFAULT) logs -f $(LOG_FLAGS)

# The default docker-compose.yml includes the base. Each enabled overlay
# selects the base explicitly.
ifneq ($(filter dev,$(COMPOSE_MODES)),)
COMPOSE_DEV := $(COMPOSE_COMMON) $(DEV_ENV_FILES) $(APP_ENV_FLAG) \
	-f docker-compose.base.yml -f docker-compose.dev.yml
TARGETS += start-dev stop-dev logs-dev

start-dev: ## Start the development stack
	@$(COMPOSE_DEV) up -d $(UP_FLAGS)

stop-dev: ## Stop the development stack and retain its containers
	@$(COMPOSE_DEV) stop

logs-dev: ## Follow the development stack logs
	@$(COMPOSE_DEV) logs -f $(LOG_FLAGS)

ifneq ($(filter start-dev-build,$(EXTRA_TARGETS)),)
start-dev-build: ## Build and start the development stack
	@$(COMPOSE_DEV) up -d --build
endif
endif

ifneq ($(filter prod,$(COMPOSE_MODES)),)
COMPOSE_PROD := $(COMPOSE_PROD_ENV) $(COMPOSE_DEFAULT) \
	-f docker-compose.base.yml -f docker-compose.prod.yml
TARGETS += start-prod stop-prod logs-prod

start-prod: ## Start the production stack
	@$(COMPOSE_PROD) up -d $(UP_FLAGS)

stop-prod: ## Stop the production stack and retain its containers
	@$(COMPOSE_PROD) stop

logs-prod: ## Follow the production stack logs
	@$(COMPOSE_PROD) logs -f $(LOG_FLAGS)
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

ifdef SHOW_ENV_VARS
TARGETS += show-env

# Match complete variable names so credentials stay out of the output.
show-env: ## Show selected images, ports and network settings
	@$(COMPOSE_DEFAULT) config --environment | \
		grep $(foreach var,$(SHOW_ENV_VARS),-e '^$(var)=') | sort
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

TARGETS += $(EXTRA_TARGETS)

# These apps share a project between default and production. Stop it once.
ifneq ($(filter stop-all,$(EXTRA_TARGETS)),)
stop-all: stop stop-dev ## Stop the default, production and development stacks
endif

# Apps opt into each cleanup command. Only down removes managed networks.
ifneq ($(filter delete,$(CLEANUP_COMMANDS)),)
TARGETS += delete-dev delete-prod delete-all

delete-dev: ## Stop and remove the development containers
	@$(COMPOSE_DEV) rm --force --stop $(DELETE_SERVICES)

delete-prod: ## Stop and remove the default or production containers
	@$(COMPOSE_PROD) rm --force --stop $(DELETE_SERVICES)

delete-all: delete-dev delete-prod ## Remove containers from both projects and keep networks
endif

ifneq ($(filter down,$(CLEANUP_COMMANDS)),)
TARGETS += down down-dev down-prod down-all

down: ## Remove the default stack containers and managed networks
	@$(COMPOSE_DEFAULT) down

down-dev: ## Remove the development stack containers and managed networks
	@$(COMPOSE_DEV) down

down-prod: ## Remove production containers and keep the external network
	@$(COMPOSE_PROD) down

down-all: down-dev down-prod ## Remove containers and managed networks from both projects
endif

# Use the same target list for .PHONY and help. The app Makefile comes first
# in MAKEFILE_LIST, so keep its descriptions when it defines an alias.
.PHONY: $(TARGETS)

help: ## List available targets and their descriptions
	@printf '%s\n' '$(APP_NAME) Docker commands'
	@awk -F ':.*## ' -v targets="$(TARGETS)" ' \
		NF == 2 && !($$1 in descriptions) { descriptions[$$1] = $$2 } \
		END { \
			count = split(targets, names, " "); \
			for (i = 1; i <= count; i++) \
				if (length(names[i]) > width) width = length(names[i]); \
			for (i = 1; i <= count; i++) \
				printf "  %-*s  %s\n", width, names[i], descriptions[names[i]]; \
		}' $(MAKEFILE_LIST)
