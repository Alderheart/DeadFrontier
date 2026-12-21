#!/usr/bin/env bash
set -euo pipefail
here="$(dirname "$0")"
"$here/godot.sh" --import
"$here/godot.sh" --fixed-fps 60 --script res://tests/run_tests.gd
