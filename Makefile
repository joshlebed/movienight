# MovieNight
#
# Quick start:
#   make setup    - Interactive setup wizard
#   make backup   - Full run (scrapes Letterboxd, scans media, generates reports)

.PHONY: help setup backup backup-local backup-force check test lint format clean \
        clear-letterboxd-user-data deploy

help:
	@echo "make setup                 Interactive setup wizard"
	@echo "make backup                Full run (Letterboxd + snapshot + reports); what the daily cron runs"
	@echo "make backup-local          Refresh local snapshot + reports only (skip Letterboxd)"
	@echo "make backup-force          Force a fresh Letterboxd scrape"
	@echo "make check                 Lint (ruff, shellcheck), format check and tests; fails if any fails"
	@echo "make test                  Just the tests"
	@echo "make format                Format code"
	@echo "make deploy                check, push, pull on the deploy host, prove it runs there"
	@echo "                           (needs deploy.local.mk; copy deploy.local.mk.example)"
	@echo "make clear-letterboxd-user-data  Clear cached watchlist/watched data for all users"

setup:
	uv sync
	@mkdir -p data/cache/letterboxd data/reports
	uv run setup-wizard

backup:
	./cron_backup.sh

# Refresh the local snapshot and reports without touching Letterboxd. Takes the
# same lock as cron_backup.sh, so it cannot race with the daily run.
backup-local:
	flock -w 600 /tmp/movienight-refresh.lock sh -c 'uv run snapshot && uv run unwatched'

backup-force:
	uv run letterboxd --ratings --force
	uv run snapshot
	uv run unwatched

# ruff lives in the `dev` extra; --extra dev makes these work on a fresh clone.
RUFF := uv run --extra dev ruff

lint:
	$(RUFF) check .

format:
	$(RUFF) format .

test:
	uv run python -m unittest discover -s tests

# The lint gate is the homelab repo's shared check.sh when this repo is checked
# out next to it (ruff with this repo's config, plus shellcheck); anywhere else
# it is plain ruff. Then the format check and the tests.
check:
	@if [ -x ../homelab/scripts/check.sh ]; then ../homelab/scripts/check.sh "$(CURDIR)"; \
	else $(MAKE) --no-print-directory lint; fi
	$(RUFF) format --check .
	@$(MAKE) --no-print-directory test

clean:
	rm -rf .ruff_cache
	find . -name __pycache__ -not -path './.venv/*' -prune -exec rm -rf {} +

clear-letterboxd-user-data:
	rm -f data/cache/letterboxd/*.json
	@echo "Cleared watchlist/watched cache for all users"

# The service is two cron jobs, so there is nothing to restart: the next run
# picks up the new code. The proof is that the host's checkout is at the pushed
# commit, the package imports under the host's uv environment, the cron entry
# points parse (--help exits before any scrape or write) and both cron scripts
# are valid bash. The target host lives in a gitignored deploy.local.mk.
-include deploy.local.mk
DEPLOY_HOST ?=
DEPLOY_DIR ?=
deploy: check
	@test -n "$(DEPLOY_HOST)" -a -n "$(DEPLOY_DIR)" || { echo "set DEPLOY_HOST and DEPLOY_DIR in deploy.local.mk (copy deploy.local.mk.example)"; exit 2; }
	git push origin main
	@want=$$(git rev-parse HEAD); \
	ssh $(DEPLOY_HOST) "cd $(DEPLOY_DIR) && git pull -q --rebase origin main && \
	  test \"\$$(git rev-parse HEAD)\" = $$want && \
	  export PATH=\"\$$HOME/.local/bin:\$$PATH\" && \
	  uv run -q python -c 'import movienight.snapshot, movienight.unwatched, movienight.letterboxd' && \
	  uv run -q letterboxd --help >/dev/null && uv run -q unwatched --help >/dev/null && \
	  bash -n cron_backup.sh && bash -n cron_refresh_on_flag.sh && \
	  echo \"✓ $(DEPLOY_HOST) at \$$(git rev-parse --short HEAD) (= pushed); package imports, cron entry points parse\""
