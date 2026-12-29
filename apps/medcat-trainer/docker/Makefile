APP_NAME := MedCAT Trainer
COMPOSE_ENV_FILE := ../env/medcat-trainer.env
EXTRA_ENV_FILES = --env-file "$(AUTH_ENV_FILE)"
CHECK_ENV := MEDCAT_TRAINER_DB_PASSWORD=check-config
TLS_FILES := root/root-ca.pem
COMPOSE_MODES := prod
UP_FLAGS := --wait

include ../../make/docker.mk

start-prod: check-tls
