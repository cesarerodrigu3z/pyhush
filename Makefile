.PHONY: install dev dev-server dev-client up down

install:            ## Install all dependencies
	cd server && uv sync
	cd client && bun install

dev:                ## Run server + client concurrently
	$(MAKE) -j2 dev-server dev-client

dev-server:
	@$(MAKE) -C server dev 2>&1 | sed -l "s/^/$$(printf '\033[36m')[server]$$(printf '\033[0m') /"

dev-client:
	@cd client && bun run dev 2>&1 | sed -l "s/^/$$(printf '\033[35m')[client]$$(printf '\033[0m') /"

up:                 ## Build and run the full stack in Docker
	docker compose up --build

down:               ## Stop the Docker stack
	docker compose down
