# MovieNight

Sync your Letterboxd watchlist with your local media library. See what's ready
to watch, what's missing, and find forgotten films you already own.

**What it does:**

- Shows which watchlist films are already in your library
- Tracks what you still need to download
- Surfaces unwatched films you've forgotten about
- Generates shared lists for movie night with friends

**How it works:** Your data lives in a separate `data/` directory that can be
its own private git repo—giving you version history, easy restore on new
machines, and automated daily backups via cron.

## Prerequisites

- [uv](https://docs.astral.sh/uv/) - Python package manager
- git
- A [Letterboxd](https://letterboxd.com) account

## Quick Start

```bash
git clone <this repo's URL> movienight
cd movienight
make setup      # Interactive wizard
make backup     # Run first backup
```

The setup wizard will:

1. Ask for your Letterboxd username(s)
2. Configure paths to your local media
3. Optionally set up a private git repo to version your backups

## Restoring on a New Machine

If you already have a backup repo from a previous setup:

```bash
git clone <this repo's URL> movienight
cd movienight
make setup      # Choose "Restore from existing backup repo"
```

## What You Get

After running `make backup`, you'll find markdown reports in `data/reports/`:

| Report                          | What it shows                                                              |
| ------------------------------- | -------------------------------------------------------------------------- |
| `solo/{user}.md`                | Your watchlist (available + missing), plus unwatched films in your library |
| `shared/{user1}_{user2}.md`     | Films both users want to watch (great for movie night)                     |
| `library.md`                    | Every film in your library, sorted by Letterboxd rating                    |

The `shared/` filename uses alphabetically-sorted usernames joined with `_`
(e.g. `shared/alice_bob.md`).

## Commands

```bash
make backup         # Full backup (uses 6-month cache)
make backup-local   # Rescan the library and rebuild reports, no Letterboxd scrape
make backup-force   # Force fresh Letterboxd scrape
```

## Running it on a schedule

Add two lines to the crontab of the machine that holds the library (adjust
the path and times):

```cron
0 7 * * *   /path/to/movienight/cron_backup.sh >> /path/to/movienight/cron.log 2>&1
*/5 * * * * /path/to/movienight/cron_refresh_on_flag.sh
```

The first is the full daily run. The second is optional: it rebuilds the
reports within minutes of the library changing, when something touches a flag
file (for example a torrent client's "run on torrent finished" hook). Set the
flag's path, and optionally a Discord webhook for a daily "new on the
watchlists" post, in `local.env` (copy `local.env.example`).

## Advanced

<details>
<summary>Manual configuration</summary>

Edit `data/config.json` directly:

```json
{
  "letterboxd_users": ["user1", "user2"],
  "media_directories": {
    "movies": "/path/to/movies",
    "tv": "/path/to/tv",
    "torrents": "/path/to/torrent/metadata"
  }
}
```

The `torrents` directory is optional - if set, generates magnet links from
`.torrent` files.

</details>

<details>
<summary>Data directory structure</summary>

```
data/
├── config.json              # Your settings
├── cache/                   # Scraped data (auto-generated)
│   ├── letterboxd/          # Watched + watchlist JSON per user
│   ├── media_library.json   # Local media scan
│   └── ratings_cache.json   # Film ratings
└── reports/                 # Human-readable output
    ├── library.md           # Whole library, sorted by Letterboxd rating
    ├── solo/
    │   └── {user}.md
    └── shared/
        └── {user1}_{user2}.md
```

</details>

<details>
<summary>Private backup repo</summary>

The `data/` directory is gitignored. The setup wizard can configure it as a
separate private repo, or do it manually:

```bash
cd data
git init
git remote add origin git@github.com:you/movienight-data.git
```

</details>

<details>
<summary>Development</summary>

```bash
make check          # Lint, format check and tests
make test           # Just the tests
make format         # Format code
make deploy         # check, push, pull on your deploy host (see deploy.local.mk.example)
```

</details>
