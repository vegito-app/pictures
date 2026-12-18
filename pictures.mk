.PHONY: init install config pull images-pull check-storage up down logs ps backup-db
init install:
	@./scripts/install.sh
config:
	@docker compose config --quiet
pull images-pull: config
	@docker compose pull
check-storage: config
	@docker compose run --rm --no-deps -T immich-server check-storage
up: check-storage
	@docker compose up -d --wait --wait-timeout 300
down:
	@docker compose down
ps:
	@docker compose ps
logs:
	@docker compose logs -f --tail=100
backup-db:
	@./scripts/backup-db.sh

.PHONY: vegito-pictures-containers-up vegito-pictures-containers-rm
vegito-pictures-containers-up: up
vegito-pictures-containers-rm: down
