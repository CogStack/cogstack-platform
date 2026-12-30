APP_NAME := MedCAT Trainer
COMPOSE_ENV_FILE := ../env/medcat-trainer.env
EXTRA_ENV_FILES = --env-file ../../nginx/env/nginx.env --env-file "$(AUTH_ENV_FILE)"
CHECK_ENV := MEDCAT_TRAINER_DB_PASSWORD=check-config MCTRAINER_BOOTSTRAP_ADMIN_PASSWORD=check-config
TLS_FILES := root/root-ca.pem
COMPOSE_MODES := prod
UP_FLAGS := --wait
EXTRA_TARGETS := provision-db

include ../../make/docker.mk

start start-prod: provision-db

provision-db: check-tls ## Create or verify the Trainer database on the running PostgreSQL service
	@bash ../../../deployment/scripts/security/provision_medcat_trainer_db.sh docker
