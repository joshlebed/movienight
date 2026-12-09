`README.md` is the human-facing overview (what this is, setup, usage); open it when a task needs those details.

# agent notes for movienight

This project is generally distributable — the README applies to anyone running
it. Deployment notes for the reference install are below.

## deployed on

A Linux media server (the host that also runs the torrent client and Jellyfin).
Two cron jobs, both idempotent:

- **Daily 7 AM** — full backup: Letterboxd scrape, local
  scan, report generation. `cron_backup.sh`. Logs to `cron.log`. After the
  data-repo commit, `scripts/post_discord_digest.py` posts a per-user
  watchlist-additions embed to Discord (same webhook media-stack uses;
  read from `media-stack/.env`). Best-effort — failure doesn't fail the
  cron. No-op on days with zero additions.
- **Every 5 min** — picks up the qBit
  torrent-finished hook flag at
  `<qbittorrent config dir>/movienight-refresh-pending` (path in `cron_refresh_on_flag.sh`). If
  present, runs `snapshot + unwatched` (no Letterboxd scrape) and clears the
  flag. `cron_refresh_on_flag.sh`. Logs to `cron-refresh.log`.

Reports land in `data/reports/` and are read by humans (no downstream
automation depends on them).

In the reference install both cron lines are managed centrally (the deployment
owns the host's crontab); `make install-cron` / `make install-refresh-cron` are
for standalone installs. The two jobs share a flock (`/tmp/movienight-refresh.lock`) so they can't
race on writes to `data/cache/media_library.json` or the report files. The
poller skips if the daily run holds the lock; the daily run waits up to 600s
for the poller.

## data directory

`data/` is gitignored on purpose — it's intended to be its own private git repo
for backup/version-history purposes. On the deployed host, check whether `data/.git`
exists and what its remote is before assuming a fresh setup. Do not commit
anything inside `data/` to this repo.

## key gotchas

1. **Library paths are per-deployment.** `data/config.json` references
   `media_directories` paths that are valid on that host only. Don't propagate
   those paths into code or docs — they're intentionally per-deployment.

2. **Letterboxd scraper has a 6-month cache** by default (`make backup`). Use
   `make backup-force` to bypass during development or after upstream Letterboxd
   changes.

3. **The cron job depends on `make` and `uv` being on the cron PATH.** If the
   daily run starts failing silently, check `crontab -l` and confirm `uv`
   resolves under `/bin/sh`.

4. **No production-critical impact** if this fails — reports just get stale.

## development

- `make setup` — interactive wizard (config + optional data-repo init)
- `make backup` — full backup, uses cache
- `make backup-force` — bypass cache
- `make install-cron` / `make uninstall-cron` — manage the cron entry
  (idempotent)
- `make check` — syntax validators + `make lint` (ruff on `src/`); run before
  every push. `make format` formats. ruff comes from the `dev` extra, pulled in
  by the targets themselves.
