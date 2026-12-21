# Dead Frontier

A top-down 3D zombie roguelike on real streets, made with Godot 4.8 and GDScript.

Hunt down waves of zombies, which stand idle until you get close or shoot them, pick one of three upgrades after each wave, and start over when you die. The arena layout and upgrade offers come from a seed.

**Phone controls:** left thumb moves, right thumb aims and fires. Tap the gun panel to reload. Landscape only.

**Computer controls:** WASD or arrows to move, mouse to aim, left click or Space to shoot, R to reload, or to restart after dying.

- `tools/test.sh` runs the headless gameplay tests.
- `tools/export_web.sh` rebuilds the browser version, which is served live from `build/web`.
- `deploy/` holds the web server, run as a user service. The VPS's Cloudflare tunnel serves it at https://zombies.foxxed.dev.
- `tools/export.sh` builds Windows and Linux into `build/`.
- `scripts/map/` builds the map from real OpenStreetMap buildings and roads, downloaded as OpenFreeMap vector tiles. Add `?lat=...&lon=...` to the page address to play somewhere else. Without a connection, it falls back to a small offline map whose house is drawn in `offline_house.txt`.
- `guns/` holds one file per gun: icon, damage, fire rate, magazine and reload time.
- `scripts/upgrades.gd` holds the upgrade pool.
