# How the game goes live

1. A pull request runs the **Build** workflow on GitHub: it builds the browser version and the game server, runs the game tests and starts the backend. Nothing goes live. The build is attached to the run as a download.
2. Merging into `main` runs the same workflow. If everything passes, it publishes the build as a release named `build-<number>`.
3. The VPS checks for a new release every minute (`dead-frontier-update.timer`). It downloads the build, checks it, switches to it, and restarts the backend only if the backend changed. If the site then does not answer properly, it goes back to the build before and skips the bad one.

If a build or a test fails on GitHub, nothing is published and the live game stays as it is. To undo a merged change, revert its pull request on GitHub, which makes a new build.

https://zombies.foxxed.dev/build.txt shows the live build number and its commit.

GitHub has no access to the VPS, and no code from a pull request runs there before it is merged.

## Addresses

A Cloudflare tunnel leads to the VPS and adds HTTPS.

| Address | Goes to |
| --- | --- |
| https://zombies.foxxed.dev | Port 8060: Caddy, which serves the game and passes `/api` on to the backend's port 8070 |
| https://zombies-admin.foxxed.dev | Port 8071: the backend's admin site |

The backend does not check who opens the admin site. Cloudflare Access does: it asks for an email address, sends a code to it, and lets only Mark through. The tunnel checks that a request has passed Access too, so the site is shut, not open, if the Access application is ever removed. Never send another address, or Caddy, to port 8071. The name has a dash because Cloudflare's free certificate does not cover `admin.zombies.foxxed.dev`.

## Game servers

The backend starts one process for each game that someone is in, from `server/` in the live build. Each gets 600 MB of memory at most, in a systemd scope of its own, so that a heavy game cannot take the backend or anything else down. They need no setting up and end by themselves. `systemctl --user list-units --type=scope` shows them, and problems are in `journalctl --user -u dead-frontier-backend`.

## On the VPS

| Path | What it is |
| --- | --- |
| `~/dead-frontier-live/current` | Points at the live build, in `builds/<number>/` (the last 5 are kept) |
| `~/dead-frontier/backend/cache` | The database: map data, players, and the stats changed on the admin site. Builds do not contain it and updates never touch it |

- Set up, or apply a change to a file in this folder: `git pull` in `~/dead-frontier`, then `deploy/install.sh`. Updates replace the game and the backend, not these files.
- See what happened: `journalctl --user -u dead-frontier-update -n 50`
- Pause updates: `systemctl --user stop dead-frontier-update.timer`, and `start` to resume.

A backend change that alters existing database tables runs on the real database, and going back to an older build does not undo it, so back the database up before merging one.
