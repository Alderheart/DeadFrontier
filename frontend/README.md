# Dead Frontier

A top-down 3D zombie roguelike on real streets, made with Godot 4.8 and GDScript.

Hunt down waves of zombies, which stand idle until they see you or hear your gun, pick one of three upgrades after each wave, and start over when you die. The arena layout and upgrade offers come from a seed.

**Phone controls:** left thumb moves, right thumb aims and fires. Tap the gun panel to reload. Landscape only.

**Computer controls:** WASD or arrows to move, mouse to aim, left click or Space to shoot, R to reload, or to restart after dying.

- `tools/test.sh` runs the headless gameplay tests.
- `tools/export_web.sh` rebuilds the browser version, which is served live from `build/web`.
- `../deploy/` holds the web server, run as a user service. The VPS's Cloudflare tunnel serves it at https://zombies.foxxed.dev.
- `tools/export.sh` builds Windows and Linux into `build/`.
- `scripts/map/` builds the world from real OpenStreetMap buildings and roads, as vector tiles. In a browser they come from the backend; other builds fetch them from OpenFreeMap directly. The world is endless: tiles download ahead of the player and the world is built in 64 m chunks around them (`town.gd`, `map_chunk.gd`, `world_map.gd`). Without a connection, it falls back to a small offline yard whose house is drawn in `offline_house.txt`.
- `HOUSES.md` explains how houses get their rooms and stairs, and how to change the rules in `scripts/map/house_rules.gd`.
- The **Admin** button (top right, or the ` key) takes an address or "lat, lon" and starts a run there. `?lat=...&lon=...` in the page address does the same.
- `guns/` holds one file per gun: icon, damage, fire rate, magazine, reload time and how far away zombies hear it (`hearing_range`, in meters).
- `scripts/upgrades.gd` holds the upgrade pool.
