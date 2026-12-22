#!/usr/bin/env bash
# Sets up automatic updates on the VPS, from the checkout in ~/dead-frontier.
# Safe to run again, and needed after a change to anything in deploy/.
#
# What is live now becomes build 0, so nothing changes for players until the
# first published build arrives, and that build has something to go back to.
set -euo pipefail
cd "$(dirname "$0")/.."
live="$HOME/dead-frontier-live"
units="$HOME/.config/systemd/user"

mkdir -p "$live/builds" "$units"
if [ ! -e "$live/current" ]; then
	rm -rf "$live/builds/0"
	mkdir "$live/builds/0"
	cp -r frontend/build/web "$live/builds/0/web"
	mkdir "$live/builds/0/backend"
	# Leaves the map database (backend/cache) where it is.
	tar -c -C backend --exclude=./cache . | tar -x -C "$live/builds/0/backend"
	echo "0 $(git rev-parse HEAD)" > "$live/builds/0/web/build.txt"
	ln -s builds/0 "$live/current"
fi
install -m 755 deploy/update.sh "$live/update.sh"
install -m 644 deploy/Caddyfile "$live/Caddyfile"
install -m 644 deploy/dead-frontier-{backend,web,update}.service deploy/dead-frontier-update.timer "$units/"

systemctl --user daemon-reload
systemctl --user restart dead-frontier-backend dead-frontier-web
for try in {1..20}; do
	if curl -fsS http://127.0.0.1:8060/api/health > /dev/null 2>&1 && curl -fsS http://127.0.0.1:8060/build.txt 2> /dev/null; then
		systemctl --user enable --now dead-frontier-update.timer
		echo "Automatic updates are on"
		exit 0
	fi
	sleep 1
done
echo "The site is not answering; automatic updates were not turned on" >&2
exit 1
