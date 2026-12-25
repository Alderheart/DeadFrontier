#!/usr/bin/env bash
# Builds the browser version into build/web, the game server into build/server, and the models
# the admin site shows into build/library. GitHub runs this for every pull
# request and merge; merged builds go live by themselves (see ../deploy/README.md).
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf build/web-next build/web-old
mkdir -p build/web-next
# Phones and the server compare this, as other files may mean other walls. The same
# game gets the same name, so a change to only the backend interrupts nobody.
git rev-parse HEAD:./ > online/build.txt
tools/godot.sh --import
tools/godot.sh --script res://tools/export_library.gd
test -s build/library/library.json
tools/godot.sh --export-release Web build/web-next/index.html
test -s build/web-next/index.wasm
# In the page itself, so that no browser runs an old copy of it with a new game.
grep -qF '/* web/late_shaders.js */' build/web-next/index.html
sed -i -e '/<script>\/\* web\/late_shaders.js \*\/<\/script>/{' -e 's/.*/<script>/' -e 'r web/late_shaders.js' -e 'a </script>' -e '}' build/web-next/index.html
# Compress once here, so phones download about a quarter of the size.
gzip -9k build/web-next/index.{wasm,pck,js,html}
rm -rf build/server
mkdir -p build/server
tools/godot.sh --export-release Server build/server/DeadFrontierServer.x86_64
test -s build/server/DeadFrontierServer.x86_64
[ ! -d build/web ] || mv build/web build/web-old
mv build/web-next build/web
rm -rf build/web-old
