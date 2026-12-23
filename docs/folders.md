# Folders

Where files go. The game's files are grouped by what they are **about**, not by what type of file they are: the zombie's scene, scripts and model sit together in `zombies/`.

**The move is not finished.** The folders below are the target. Until the old files move, all at once, see [Until the move](#until-the-move).

## The repository

| Folder | Holds |
| --- | --- |
| `frontend/` | The Godot project. Everything the game loads |
| `backend/` | The Node server, and `guns.json`, every gun's stats |
| `deploy/` | Packing a build and running it on the server |
| `docs/` | Everything written about the game. A folder's `README.md` only says how to use that folder |
| `tools/` | Programs that make things for the game but run without Godot, one folder each |

## The game: `frontend/`

| Folder | Holds |
| --- | --- |
| `main/` | Starting and running a run: the main scene, camera, effect warm-up, the backend's address |
| `player/` | The player: scene, movement, animation, model |
| `zombies/` | Zombies: scene, behaviour, animation, models, ragdolls |
| `guns/` | One `.tres` file and icon for each gun, the code they share, the flash and the bullet trail |
| `guns/models/` | Guns as held in the hand |
| `items/` | What all items share, and items that are not guns |
| `items/models/` | Items that are not guns, as held in the hand |
| `map/` | The world as a whole: what is where, chunks, streaming, paths |
| `map/data/` | Fetching and decoding map data, and looking up addresses |
| `map/ground/` | Grass, roads and sidewalks |
| `map/houses/` | Buildings: floor plans, their rules, furniture, wall and floor shaders |
| `map/street/` | Things standing on streets: traffic lights, signs, benches, cars |
| `map/trees/` | Trees |
| `ui/` | Everything drawn on the screen: HUD, hotbar, touch controls, minimap, admin menu and their pictures |
| `tests/` | Tests and their saved map data. Not in the published game |
| `tools/` | Scripts that need Godot: making models and textures, testing, building |

## Choosing a folder

- Ask what the file is about. A zombie's texture goes in `zombies/`, a tree shader in `map/trees/`.
- Used by several folders? Put it with the thing it describes. If it describes none of them, put it in the closest folder above them all, as `mesh_builder.gd` is in `map/`.
- Make a new folder for a new subject once it has about three files. Never make one for a file type, such as `scripts/` or `textures/`.
- Generated files go where they are used. The script that makes them stays in `tools/`.
- Name files in `snake_case`, after their class. Files for one gun carry its `id`.
- `guns/` itself may hold no `.tres` files but guns, because the game and a test read every one there.

## Until the move

Other work is changing the old files, so they stay put until it has merged. Meanwhile:

- **A new file goes straight into its folder above**, even if that folder does not exist yet.
- **Do not move an old file** as part of other work.

| Now in `frontend/` | Goes to |
| --- | --- |
| `scenes/main.tscn`; `scripts/`: `main`, `camera_rig`, `warm_up`, `backend` | `main/` |
| `scenes/player.tscn`; `scripts/player*`; `models/player.*` | `player/` |
| `scenes/zombie.tscn`; `scripts/`: `zombie`, `zombie_model`, `ragdoll`; `models/zombie.*` | `zombies/` |
| `scripts/`: `gun`, `gun_stats`, `muzzle_flash`, `bullet_trail` | `guns/` |
| `models/pistol.*` | `guns/models/` |
| `guns/glock19.png` | `guns/g19.png`, to match its `id` |
| `scenes/hud.tscn`; `scripts/`: `hud`, `hotbar`, `gun_panel`, `touch_controls`, `sprint_button`, `minimap`, `admin_menu`, `zombie_pointer` | `ui/` |
| `scripts/map/`: `town`, `map_chunk`, `world_map`, `mesh_builder`, `frame_budget`, `place_seed` | `map/` |
| `scripts/map/`: `map_loader`, `vector_tile`, `geocoder` | `map/data/` |
| `shaders/`: `ground`, `road_paint`, `sidewalk`; `textures/`: `asphalt`, `concrete`, `grass`, `sidewalk` | `map/ground/` |
| `scripts/map/`: `house_plan`, `house_rules`, `offline_house.txt`; `shaders/building_*` | `map/houses/` |
| `scripts/map/street_objects.gd`; `shaders/street_object.gdshader`; `models/street_objects.*` | `map/street/` |
| `scripts/map/tree_kit.gd`; `shaders/tree_crown.gdshader`; `textures/`: `bark`, `leaves` | `map/trees/` |
| `HOUSES.md` | `docs/houses.md` |

`scenes/`, `scripts/`, `models/`, `shaders/` and `textures/` are then gone.
