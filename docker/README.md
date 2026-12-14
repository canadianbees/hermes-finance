# Running hermes-finance in Docker

One image, one SQLite file in a volume, behind your own reverse proxy. Nothing here changes the app.

## 1. Build

On the server, in a checkout of this repository:

```sh
docker compose build
# optional extras (the MCP server, PDF import, Enable Banking signing):
docker compose build --build-arg EXTRAS="--extra mcp --extra pdf"
```

The image runs as an unprivileged user (uid 1000). Two named volumes hold the data: `finance-data` (the database) and
`finance-config` (the secrets file). If you switch them to bind mounts, `chown 1000:1000` the directories first.

## 2. Enroll the built-in login (once)

A server reachable from other devices refuses to start until something protects it, and the built-in login (a password,
an authenticator app and recovery codes) can only be enrolled from the server's own loopback. So the first run is bound
to `127.0.0.1` on the host network, and you reach it through an SSH tunnel.

On the server:

```sh
docker compose --profile setup up finance-setup
```

On your own computer, in another terminal:

```sh
ssh -L 8765:127.0.0.1:8765 you@your-server
```

Open `http://localhost:8765`, go to **Settings → Access & security**, set up the built-in login, and choose it as the
access mode. Then stop the setup container (Ctrl-C, then `docker compose --profile setup down`).

Locked out later? `docker compose exec finance finance access reset-login` removes the login and returns to "This
computer only" (the dashboard then refuses to start on a network address until you enroll again).

## 3. Run it

```sh
docker compose up -d finance
docker compose logs -f finance        # a refusal to start prints its reason here
```

Point your reverse proxy (Nginx Proxy Manager, Caddy, Traefik) at `http://<server>:8765` and serve it over HTTPS. If you
reach the dashboard through a proxy, put the public URL in a `.env` file next to `compose.yaml`:

```sh
echo 'FINANCE_PUBLIC_URLS=https://finance.example.com' > .env
docker compose up -d finance
```

Without the built-in login the app will not start on a network address. The proxy-identity mode is also supported, but
it needs your proxy named as a trusted peer, and the docs warn against naming a Docker bridge address.

## 4. Syncing, backups, updates

- **Sync.** The app runs no scheduler. Run `docker compose exec finance finance sync`, use **Sync now** in the dashboard,
  let Hermes's jobs do it, or start the optional sidecar: `docker compose --profile sync up -d finance-sync` (one
  `finance sync --scheduled` a day).
- **Backup.** `docker compose exec finance finance backup --out /data/backup.db` writes a copy with bank tokens and the
  login taken out. Back up the `finance-data` volume too; the database is the whole ledger.
- **Update.** `git pull && docker compose build && docker compose up -d finance`. The database upgrades itself on start,
  one way: take a backup first, and don't downgrade.
- **Secrets.** Keys you paste into the dashboard go to the `finance-config` volume (`secrets.env`, 0600). They are never
  written into the image, the compose file or the database.
