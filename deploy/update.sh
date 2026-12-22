#!/usr/bin/env bash
# Puts the newest published build live. Run every minute by
# dead-frontier-update.timer; does nothing when there is no newer build.
#
# Each build gets its own folder, and `current` points at the live one. If a
# new build does not answer properly, `current` goes back to the one before.
# The map database is not in here (see CACHE_DIR in the backend's unit), so
# updates never touch it.
set -euo pipefail
repo="${DEAD_FRONTIER_REPO_URL:-https://github.com/alderheart/deadfrontier}"
live="${DEAD_FRONTIER_LIVE:-$HOME/dead-frontier-live}"
web="${DEAD_FRONTIER_WEB:-http://127.0.0.1:8060}"
keep=5

mkdir -p "$live/builds"
cd "$live"
exec 9> update.lock
flock -n 9 || exit 0

fetch() { curl -fsSL --retry 2 --connect-timeout 10 --max-time 300 "$@"; }

latest="$(fetch "$repo/releases/latest/download/latest.txt")" || { echo "Could not check for a new build"; exit 0; }
read -r build sum <<< "$latest"
[[ "$build" =~ ^[0-9]+$ && "$sum" =~ ^[0-9a-f]{64}$ ]] || { echo "latest.txt is not valid"; exit 1; }
before="$(basename "$(readlink current)")"
# A build that failed is skipped until a newer one comes out.
failed="$(cat failed 2>/dev/null || echo 0)"
(( build > before && build > failed )) || exit 0

echo "Build $build is out (live: $before)"
rm -rf incoming
mkdir incoming
fetch -o incoming/build.tar.gz "$repo/releases/download/build-$build/dead-frontier.tar.gz"
echo "$sum  incoming/build.tar.gz" | sha256sum --check --quiet
tar -xzf incoming/build.tar.gz -C incoming --no-same-owner
rm incoming/build.tar.gz
test -s incoming/web/index.html
test -s incoming/web/index.wasm
test -s incoming/backend/server.js
rm -rf "builds/$build"
mv incoming "builds/$build"

backend_changed=1
diff -rq "builds/$before/backend" "builds/$build/backend" > /dev/null && backend_changed=0

switch_to() {
	ln -sfn "builds/$1" current.next
	mv -T current.next current
	if (( backend_changed )); then systemctl --user restart dead-frontier-backend; fi
}

healthy() {
	local try
	for try in {1..20}; do
		if [[ "$(curl -fsS --max-time 5 "$web/build.txt" 2>/dev/null)" == "$1 "* ]] \
			&& curl -fsS --max-time 5 "$web/api/health" > /dev/null 2>&1; then
			return 0
		fi
		sleep 1
	done
	return 1
}

# A failed restart is caught by the health check.
switch_to "$build" || true
if ! healthy "$build"; then
	echo "Build $build does not work; going back to $before"
	echo "$build" > failed
	switch_to "$before"
	exit 1
fi
echo "Build $build is live"

ls builds | sort -nr | tail -n +$((keep + 1)) | while read -r old; do
	[[ "$old" == "$build" || "$old" == "$before" ]] || rm -rf "builds/$old"
done
