SHELL := /usr/bin/env bash
.SHELLFLAGS := -o pipefail -c
.DEFAULT_GOAL := help

.PHONY: help start-openbao start-openbao-dev

help: ## List OpenBao Docker commands
	@$(MAKE) --no-print-directory -C docker help

start-openbao: ## Start the persistent OpenBao server
	@$(MAKE) --no-print-directory -C docker start-prod

start-openbao-dev: ## Start the in-memory OpenBao server
	@$(MAKE) --no-print-directory -C docker start-dev
