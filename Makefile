.PHONY: up down logs test test-api test-worker reset

up:          ## Build and start the local stack
	docker compose up --build -d

down:        ## Stop the local stack
	docker compose down

logs:        ## Follow logs for all services
	docker compose logs -f

reset:       ## Stop the stack and delete local data
	docker compose down -v

test: test-api test-worker

test-api:
	cd services/api && python -m pytest -q

test-worker:
	cd services/worker && python -m pytest -q
