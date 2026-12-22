#!/usr/bin/env bash
# Packs the web build and the backend for the VPS.
#   pack.sh <build number> <commit> <output folder>
set -euo pipefail
build="$1" commit="$2"
mkdir -p "$3"
out="$(cd "$3" && pwd)"
cd "$(dirname "$0")/.."
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
cp -r frontend/build/web "$stage/web"
# Only files in git, so a local map database can never end up in a build.
git archive HEAD backend | tar -x -C "$stage"
echo "$build $commit" > "$stage/web/build.txt"
tar -czf "$out/dead-frontier.tar.gz" -C "$stage" web backend
echo "$build $(sha256sum "$out/dead-frontier.tar.gz" | cut -d' ' -f1)" > "$out/latest.txt"
