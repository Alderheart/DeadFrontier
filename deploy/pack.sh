#!/usr/bin/env bash
# Packs the web build, the game server and the backend for the VPS.
#   pack.sh <build number> <commit> <output folder>
set -euo pipefail
build="$1" commit="$2"
mkdir -p "$3"
out="$(cd "$3" && pwd)"
cd "$(dirname "$0")/.."
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
cp -r frontend/build/web "$stage/web"
cp -r frontend/build/server "$stage/server"
# Only files in git, so a local map database can never end up in a build.
git archive HEAD backend | tar -x -C "$stage"
# The admin site shows them, and a build has no other copy outside the game's own package.
mkdir -p "$stage/backend/admin/icons"
cp frontend/guns/*.png frontend/items/*.png frontend/gear/*.png "$stage/backend/admin/icons/"
mkdir -p "$stage/backend/admin/library"
cp frontend/build/library/*.* "$stage/backend/admin/library/"
echo "$build $commit" > "$stage/web/build.txt"
tar -czf "$out/dead-frontier.tar.gz" -C "$stage" web server backend
echo "$build $(sha256sum "$out/dead-frontier.tar.gz" | cut -d' ' -f1)" > "$out/latest.txt"
