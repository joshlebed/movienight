`README.md` is the human-facing overview (what this is, setup, usage); open it when a task needs those details.

# agent notes for movienight

This repo is **public** and distributable: the README applies to anyone running
it. Nothing about a particular install belongs in tracked files — no host
names, addresses, user names or absolute paths. Per-deployment values live in
three gitignored files:

| file | holds | template |
| --- | --- | --- |
| `data/config.json` | Letterboxd users, library paths | `config.example.json` |
| `local.env` | refresh-flag path and Discord webhook for the cron scripts | `local.env.example` |
| `deploy.local.mk` | `DEPLOY_HOST` / `DEPLOY_DIR` for `make deploy` | `deploy.local.mk.example` |

## layout

- `src/movienight/` — the package. `letterboxd` (scrape), `snapshot` (scan the
  library), `unwatched` (reports), `film_matcher` (folder → Letterboxd match;
  the one home of title normalisation and fuzzy matching), `setup` (wizard).
- `cron_backup.sh` — the daily run: scrape, scan, reports, commit and push
  `data/`, then `scripts/post_discord_digest.py` posts the watchlist additions
  (best-effort; skipped when no webhook is configured or nothing was added).
- `cron_refresh_on_flag.sh` — the poller: when the file named by
  `MOVIENIGHT_REFRESH_FLAG` exists, run `snapshot` + `unwatched` (no scrape)
  and clear it. Logs to `cron-refresh.log`.
- `tests/` — unit tests for the pure matching logic.

The two cron scripts share a flock (`/tmp/movienight-refresh.lock`) so they
cannot race on `data/cache/media_library.json` or the reports: the poller
skips if the daily run holds it; the daily run waits up to 600 s.

## running it on a schedule

This repo installs no cron entries. Whoever owns the host's crontab adds two
lines: `cron_backup.sh >> cron.log 2>&1` daily, and `cron_refresh_on_flag.sh`
every few minutes. Cron gives no useful PATH; both scripts add `~/.local/bin`
themselves so `uv` resolves.

## check and deploy

- `make check` — the lint gate (ruff with this repo's config over the whole
  repo, plus shellcheck when the shared `check.sh` is checked out alongside),
  `ruff format --check`, then the tests. Run before every push.
- `make format` — apply the formatter.
- `make deploy` — `check`, push, pull on `DEPLOY_HOST`, then a `✓` line
  proving the host's checkout is at the pushed commit, the package imports
  there and the cron entry points parse. Nothing is restarted: the next cron
  run uses the new code.

## data directory

`data/` is gitignored on purpose — it is meant to be its own private git repo
(backup and version history). On a deployed host, check whether `data/.git`
exists and what its remote is before assuming a fresh setup. Never commit
anything inside `data/` to this repo.

## key gotchas

1. **The watched-films scrape is cached for 6 months** (`make backup`);
   watchlists are always fetched fresh. `make backup-force` bypasses the cache
   during development or after Letterboxd changes its pages.

2. **`rapidfuzz` is optional** (the `fuzzy` extra). Without it matching falls
   back to `difflib`, with slightly different scores; tests must pass either
   way.

3. **Nothing depends on the reports.** If a run fails, they are just stale.
