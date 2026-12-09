#!/usr/bin/env bash
# cron_refresh_on_flag.sh — run every few minutes from cron. If the flag file
# named by MOVIENIGHT_REFRESH_FLAG (set in local.env) exists, run snapshot +
# unwatched and clear it. Something else touches the flag when the library
# changes, e.g. a torrent client's "run on torrent finished" hook.
#
# Skips if the daily backup holds the lock: cron_backup.sh is the backstop, so
# a skipped poll only means the reports are stale until the next daily run.
# With no flag configured this script does nothing.

set -u

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null  # per-deployment file, absent from the repo
[ -f "$REPO_DIR/local.env" ] && . "$REPO_DIR/local.env"

FLAG="${MOVIENIGHT_REFRESH_FLAG:-}"
LOCK=/tmp/movienight-refresh.lock
LOG="$REPO_DIR/cron-refresh.log"

[ -n "$FLAG" ] && [ -f "$FLAG" ] || exit 0

ts() { date '+%Y-%m-%dT%H:%M:%S%z'; }
log() { echo "$(ts) $*" >> "$LOG"; }

# Acquire-or-skip. Holding fd 9 keeps the lock until script exit.
exec 9>"$LOCK"
if ! flock -n 9; then
    log "skip: another refresh holds $LOCK (likely the daily backup)"
    exit 0
fi

# Remove the flag now, so a change that lands during this run triggers the
# next poll instead of being absorbed into this one.
rm -f "$FLAG"

# uv lives in ~/.local/bin, which is not on cron's default PATH.
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"

cd "$REPO_DIR" || exit 1
log "start: snapshot + unwatched"
{
    uv run snapshot
    uv run unwatched
} >> "$LOG" 2>&1
log "done"
