# Dead Frontier

A first-person zombie roguelike on real streets, made with Godot 4.8 and GDScript.

Explore while zombies stand idle, outdoors and in dark buildings, until they see you or hear your gun. Start over when you die. For how the code fits together, see the [game guide](../docs/game-guide.md).

**Phone controls:** the left thumb moves, the right one looks around, and a button fires. Hold the sprint button to run while energy lasts. The two buttons left of it jump and crouch. Tap the gun panel or the reload button to reload, and the bag beside the hotbar to open the inventory. Tap the minimap for the full map: drag it with one finger and zoom with two. Landscape only. The settings (the sliders button under the minimap) have a slider for how fast you look around.

**Computer controls:** WASD or arrows to move, Shift to sprint, Space to jump, Ctrl to crouch and again to stand up, the mouse to look around, left click to shoot, R to reload, or to restart after dying, 1 to 4 or the wheel to pick a slot, I for the inventory, M for the full map. A click catches the mouse and Escape lets it go.

**Inventory** — Select a worn item with an orange grid to see its pockets. Drag an item onto another marked piece of gear to stow it, or drag across the gear and into a specific cell.

**Treatment** — Open the inventory and drag a field dressing from the right card onto an injured body part’s bar on the left. You can also select the dressing and then select the bar. One dressing restores up to 20 HP.

**Driving:** W is the gas, S brakes and then reverses, A and D steer, F gets out.

- `tools/test.sh` runs the headless gameplay tests.
- `tools/export_web.sh` builds the browser version into `build/web`. Merging into `main` does this on GitHub and puts the result live.
- `../deploy/` explains how builds reach https://zombies.foxxed.dev.
- `tools/export.sh` builds Windows and Linux into `build/`.
- `map/` builds the world from real OpenStreetMap buildings and roads, as vector tiles. In a browser they come from the backend; other builds fetch them from OpenFreeMap directly. The world is endless: tiles download ahead of the player and the world is built in 64 m chunks around them (`town.gd`, `map_chunk.gd`, `world_map.gd`). Without a connection, it falls back to a small offline yard whose house is drawn in `offline_house.txt`.
- [`docs/houses.md`](../docs/houses.md) explains how buildings get their rooms, stairs and furniture, and how to change the rules in `map/houses/house_rules.gd`.
- `map/houses/furniture.glb` holds the tables, chairs, beds, nightstands, TV stands, desks, bookshelves, sinks, toilets, showers, kitchens, metal racks and parts of couches, made by `tools/make_furniture.gd`. `map/houses/furniture_rules.gd` says which rooms they go in, and `map/houses/furniture.gd` arranges them.
- **Admin** in the settings (the sliders button under the minimap, or straight there with the ` key) has categories of testing tools. **World** takes an address or "lat, lon" and starts a run there. `?lat=...&lon=...` in the page address does the same. **Items** gives you any item: worn, in the hotbar, or in what you are wearing.
- `guns/` holds one file per gun. Name, type, damage, magazine, power and standing and moving accuracy (all 1 to 10), vertical and horizontal recoil, sway and ammo type are copies of `../backend/guns.json`, for playing without the backend, whose numbers win. Icon, fire rate, reload time and how far away zombies hear it (`hearing_range`, in meters) are only here.
- `gear/` holds what can be worn. `pockets` are the cells it brings, `cells` those it takes when carried. Its name and protection are copies of `../backend/gear.json`.
- `items/` holds everything else that can be held. A melee weapon's name, type, damage, power, length, weight, speed, damage type and noise are copies of `../backend/melee.json`.
- `player/` holds the player, `zombies/` the zombies, and `guns/models/` the pistol in the player's hand, which every gun uses for now. `tools/make_characters.gd` makes their meshes, pixel-art textures and animations; edit it and run it again to change them. `player_model.gd` and `zombie_model.gd` play the animations.
- `map/street/street_objects.glb` holds the traffic lights, stop signs, street lights, bus stops, hydrants, benches, mailboxes and trash cans, made by `tools/make_street_objects.gd` with one shared texture. `street_objects.gd` beside it places them and the crosswalks from Overture's data, turns lights and signs to face the traffic, and never adds one the data does not have. Only benches and trash cans are also made up, for city streets, by `street_furniture.gd`.
- `zombies/ragdoll.gd` makes dead zombies fall as physics bodies, and deletes the physics once they lie still. Its constants set how long bodies stay and how many there can be. The Admin menu has a slider that multiplies every gun's knockback, for trying values out; it resets when the page reloads.
