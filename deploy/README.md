# How the game goes live

1. A pull request runs the **Build** workflow on GitHub: it builds the browser version, runs the game tests and starts the backend. Nothing goes live. The build is attached to the run as a download.
2. Merging into `main` runs the same workflow. If everything passes, it publishes the build as a release named `build-<number>`.
3. The VPS checks for a new release every minute (`dead-frontier-update.timer`). It downloads the build, checks it, switches to it, and restarts the backend only if the backend changed. If the site then does not answer properly, it goes back to the build before and skips the bad one.

If a build or a test fails on GitHub, nothing is published and the live game stays as it is. To undo a merged change, revert its pull request on GitHub, which makes a new build.

https://zombies.foxxed.dev/build.txt shows the live build number and its commit.

GitHub has no access to the VPS, and no code from a pull request runs there before it is merged.

## On the VPS

| Path | What it is |
| --- | --- |
| `~/dead-frontier-live/current` | Points at the live build, in `builds/<number>/` (the last 5 are kept) |
| `~/dead-frontier/backend/cache` | The map database. Builds do not contain it and updates never touch it |

- Set up, or apply a change to a file in this folder: `git pull` in `~/dead-frontier`, then `deploy/install.sh`. Updates replace the game and the backend, not these files.
- See what happened: `journalctl --user -u dead-frontier-update -n 50`
- Pause updates: `systemctl --user stop dead-frontier-update.timer`, and `start` to resume.

A backend change that alters existing database tables runs on the real database, and going back to an older build does not undo it, so back the database up before merging one.
