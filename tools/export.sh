#!/usr/bin/env bash
# Builds Windows and Linux into build/.
set -euo pipefail
here="$(dirname "$0")"
mkdir -p "$here/../build/windows" "$here/../build/linux"
"$here/godot.sh" --import
"$here/godot.sh" --export-release Windows build/windows/DeadFrontier.exe
"$here/godot.sh" --export-release Linux build/linux/DeadFrontier.x86_64
