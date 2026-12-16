.DEFAULT_GOAL := check-config

.PHONY: start stop check-config

start:
	docker compose up -d --wait

stop:
	docker compose stop

check-config:
	docker compose config --quiet
