.PHONY: up down logs test test-api test-worker reset lock audit secrets reconcile

secrets:     ## Create any missing local secret files in .secrets/ (F06)
	./scripts/make-secrets.sh

up: secrets  ## Build and start the local stack
	docker compose up --build -d

down:        ## Stop the local stack
	docker compose down

logs:        ## Follow logs for all services
	docker compose logs -f

reset:       ## Stop the stack and delete local data
	docker compose down -v

test: test-api test-worker

# Tests run in Python 3.12 from the lockfile, the same versions the images use.
test-api:
	cd services/api && uv run --python 3.12 --frozen pytest -q

test-worker:
	cd services/worker && uv run --python 3.12 --frozen pytest -q

lock:        ## After editing a pyproject.toml: re-lock and regenerate the hashed requirements
	for s in api worker; do \
	  (cd services/$$s && uv lock && \
	   uv export --frozen --no-dev --no-emit-project --format requirements.txt -o requirements.txt && \
	   uv export --frozen --all-groups --no-emit-project --format requirements.txt -o requirements-dev.txt); \
	done

audit:       ## Known-vulnerability scan of the locked dependencies (F03)
	for s in api worker; do \
	  uvx pip-audit==2.10.1 -r services/$$s/requirements.txt --require-hashes --disable-pip; \
	done

reconcile:   ## SR-13: prove every balance from its transfers; exit 1 if anything is off
	docker compose run --rm --no-deps worker python -m worker.reconcile
