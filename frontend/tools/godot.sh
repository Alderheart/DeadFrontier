#!/usr/bin/env bash
# Runs Godot headless with a memory cap, because this VPS also hosts a live
# Minecraft server. Override the cap with GODOT_MEM, e.g. GODOT_MEM=3G.
set -euo pipefail
cd "$(dirname "$0")/.."
# GitHub's build machines have nothing else to protect.
if [ -n "${CI:-}" ]; then exec "$HOME/.local/bin/godot" --headless "$@"; fi
exec systemd-run --user --pipe --wait --quiet \
	-p MemoryMax="${GODOT_MEM:-2500M}" -p MemorySwapMax=0 -p OOMScoreAdjust=1000 -p Nice=19 \
	--working-directory="$PWD" "$HOME/.local/bin/godot" --headless "$@"
