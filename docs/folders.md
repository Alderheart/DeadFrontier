# Folders

Where files go. The game's files are grouped by what they are **about**, not by what type of file they are: the zombie's scene, scripts and model sit together in `zombies/`.

## The repository

| Folder | Holds |
| --- | --- |
| `frontend/` | The Godot project. Everything the game loads |
| `backend/medical/` | Lists of real hospitals and clinics, one file for each state, made by `backend/tools/medical-list.js` |
| `backend/` | The Node server, and the numbers it serves: `guns.json`, `melee.json`, `gear.json`, `zombies.json` and `vitals.json`. `buildings.json` holds places made by hand |
| `backend/admin/` | The admin site's page |
| `deploy/` | Packing a build and running it on the server |
| `docs/` | Everything written about the game. A folder's `README.md` only says how to use that folder |
| `tools/` | Programs that make things for the game but run without Godot, one folder each |

## The game: `frontend/`

| Folder | Holds |
| --- | --- |
| `audio/` | The game mix, effects and loops. See [sound sources](sound-sources.md) for licenses |
| `main/` | Starting and running a run: the main scene, camera, first person and its sky, effect warm-up, the backend's address, the stats it serves |
| `online/` | Playing together: the game server, the phone's connection to it, what they send each other, and other players as shown |
| `player/` | The player: scene, movement, animation, model, and what the backend keeps about them |
| `player/clothes/` | Textures and materials of clothes as worn. The meshes are in `player.glb`, and the items in `gear/` |
| `zombies/` | Zombies: scene, behaviour, animation, models, ragdolls, blood |
| `zombies/types/` | One `.tres` file for each type of zombie, with its stats |
| `guns/` | One `.tres` file and icon for each gun, the code they share, the flash and the bullet trail |
| `guns/models/` | Textures and materials of guns as held in the hand. The meshes are in `player.glb` |
| `gear/` | What can be worn: one `.tres` file and icon each, and the code they share |
| `items/` | What all items share, and items that are not guns |
| `items/models/` | The same for items that are not guns |
| `loot/` | Searching furniture and trunks: what each holds, what is in reach, and the player's side of it. The highlight is in `map/`, as furniture and cars are drawn with it |
| `map/` | The world as a whole: what is where, chunks, streaming, paths |
| `map/data/` | Fetching and decoding map data, and looking up addresses |
| `map/far/` | The map as seen from far off, past the chunks: its cells, colors, shaders and the pictures of trees |
| `map/ground/` | The ground: how high it is, grass, roads with their lines and curbs, sidewalks and driveways |
| `map/water/` | Rivers, lakes and streams where the land has heights: their level, banks and beds, and the water's shader |
| `map/bridges/` | Bridges: which roads are on a deck, how high it is, and the four kinds that are built |
| `map/houses/` | Buildings: floor plans, their rules, furniture, wall and floor shaders |
| `map/street/` | Things standing on streets: traffic lights, signs, benches, power poles and their cables, cars |
| `map/yards/` | Backyards: what is in them, fences, patios, porches and pools |
| `map/trees/` | Trees |
| `map/plants/` | Low plants: tufts of grass, flowers and bushes |
| `vehicles/` | Working cars: what they allow, how they drive and look, and what the player can do with them. Wrecks are in `map/street/` |
| `library/` | The list of every decoration and world object, in groups, with what can vary about each |
| `library/models/` | Finished models that no script makes, a folder for each group. Its `README.md` says how to add one |
| `interactions/` | What is done by hand on a panel over the game, such as picking a lock: the panel, each kind, and their pictures |
| `ui/` | Everything drawn on the screen: HUD, hotbar, inventory, touch controls, minimap, full map, settings, admin menu and their pictures |
| `web/` | What the page has that Godot does not make. `tools/export_web.sh` puts it in |
| `tests/` | Tests and their saved map data. Not in the published game |
| `tools/` | Scripts that need Godot: making models and textures, testing, building |

## Choosing a folder

- Ask what the file is about. A zombie's texture goes in `zombies/`, a tree shader in `map/trees/`.
- Used by several folders? Put it with the thing it describes. If it describes none of them, put it in the closest folder above them all, as `mesh_builder.gd` is in `map/`.
- Make a new folder for a new subject once it has about three files. Never make one for a file type, such as `scripts/` or `textures/`.
- Generated files go where they are used. The script that makes them stays in `tools/`.
- Name files in `snake_case`, after their class. Files for one gun carry its `id`.
- `guns/` itself may hold no `.tres` files but guns, because the game and a test read every one there.
