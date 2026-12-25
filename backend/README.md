# Dead Frontier backend

Serves map data and the stats of weapons, gear and zombies for the game, keeps how each player is doing, and runs the admin site where the stats are changed. Needs Node 22 or newer, and no packages.

```
node server.js            # the game's part on 127.0.0.1:8070, the admin site on 127.0.0.1:8071
```

| Route | What it returns |
| --- | --- |
| `GET /api/health` | `{ "ok": true }` |
| `GET /api/guns` | `{ "guns": [...] }`, each with `id`, `name`, `type`, `damage`, `magazine_size`, `power`, `standing_accuracy` and `moving_accuracy` (all 1 to 10), `vertical_recoil` and `horizontal_recoil` and `sway` (degrees), `ammo_type`, `fire_interval` and `reload_time` (seconds) and `hearing_range` (meters) |
| `GET /api/melee` | `{ "melee": [...] }`, each with `id`, `name`, `type`, `damage`, `power` (1 to 10), `length` (meters), `weight` (kilograms), `speed` (1 is what its weight gives), `damage_type` (`blunt` or `sharp`) and `hearing_range` (meters) |
| `GET /api/gear` | `{ "gear": [...] }`, each with `id`, `name`, `type` (where it is worn) and `protection` (percent less damage) |
| `GET /api/zombies` | `{ "zombies": [...] }`, one for each type, with `id`, `name` and the stats in `zombies.js` |
| `GET /api/variations` | `{ "variations": [...] }`, the versions of models made on the admin site, each with `id`, `thing` (the model), `name`, `options`, `colors` by part, and `size` (1 is as made) |
| `GET /api/players/{id}` | `{ "vitals", "saved" }`: the maximum of `energy`, `thirst` and `hunger` and how fast the last two run down, and for each part of the body under `health` its maximum and the percent of hits that land there; then the player's own values, or null for a new player |
| `PUT /api/players/{id}` | Saves `{ "health": { "head", "torso", "arms", "legs" }, "energy", "thirst", "hunger" }`. Health as one number up to 100, as it used to be, is still taken, and shared out over the parts |
| `POST /api/games` | Makes a game at `{ "lat", "lon" }`: `{ "id", "seed", "lat", "lon", "ground", "age", "same_map" }`. `ground` is how many meters above the sea the place is, from which the game counts its heights, or null where that is not known in time, and then the game's world is level. With `"after"`, the id of a game at the same place, it gets that game's map, and `same_map` is true |
| `GET /api/games/{id}` | The game, to join it, or 404. `age` is how many seconds ago it was made, which sets its time of day |
| `GET /api/games/{id}/tiles/14/{x}/{y}.json` | The hash of each part of a tile (`tile`, `entrances`, `overture`, `canopy`, `elevation`, `medical`, `building_shapes`), the same for everyone in the game, and of `building_details`, which is always the newest. Null for a part there was nothing of |
| WebSocket `/api/games/{id}/play` | The game's own server, which is started if need be (`rooms.js`). 503 when it cannot run, and then phones play on alone. `node tools/join-game.js <address>` checks that it works |
| `PUT /api/buildings` | Changes what is known about one building: `{ "at": [lon, lat], "change": { "type", "material" } }`, with only the fields to change, and null for what the map says. Answers `{ "building" }`. Needs `Authorization: Bearer` and a key from the admin site, or it answers 403 |
| `GET /api/map/{hash}` | That part, as the routes below give it. The game gets its map through these |
| `GET /api/tiles/14/{x}/{y}.pbf` | An OpenStreetMap vector tile with buildings and roads (zoom 14 only), gzipped |
| `GET /api/geocode?q=...` | `{ "lat", "lon", "name" }` for an address, or 404 |
| `GET /api/entrances/14/{x}/{y}.json` | Doors and single trees marked in OpenStreetMap, from Overpass |
| `GET /api/overture/14/{x}/{y}.json` | Overture buildings (use, height, floors; outlines of ones OpenStreetMap lacks), fences, businesses, street objects (`street`), and what a few buildings are made of (`facades`) |
| `GET /api/medical/14/{x}/{y}.json` | Buildings in the tile that are hospitals or clinics: a point inside each, `kind` (`hospital` or `clinic`), `type` and name |
| `GET /api/medical?state=TN&city=Nashville&kind=hospital` | `{ "places": [...] }`, every hospital and clinic on the lists, with name, type, address and building. Leave out what you do not want to filter by |
| `GET /api/elevation/14/{x}/{y}.json` | How high the land is on a 129 x 129 grid over the tile, edges included, so that neighbours share them: `{ "available", "grid", "values" }`, in centimeters above the sea, each as the step from the one before. United States only; elsewhere `available` is false |
| `GET /api/canopy/14/{x}/{y}.json` | Percent of the ground under trees on a 128 x 128 grid over the tile (Meta and WRI tree heights, worldwide), which sets how many trees grow |

Everything fetched is kept in one SQLite database, `cache/backend.sqlite`, through `store.js` (Node's built-in `node:sqlite`). Tiles come from [OpenFreeMap](https://openfreemap.org) and are kept for 30 days, so each one is downloaded once for all players; if OpenFreeMap is down, older tiles are still served. Address lookups go to Nominatim (at most one a second, as its rules ask), with Photon as a backup.

Heights come from the USGS's [3D Elevation Program](https://www.usgs.gov/3d-elevation-program), through its image service at `elevation.nationalmap.gov`, one request for each tile, kept in SQLite for good. They are in the public domain. A tile outside the country, or one the service has no heights for, is kept as having none; a request that failed is asked again later. The service is slow at times, 10 to 20 seconds a tile, and a game waits 5 seconds for a tile's heights and 4 for those of its start. What comes later is kept all the same, and the next game at the place gets a fresh map for it instead of the map of the game before.

Tree canopy comes from the [High Resolution Canopy Height Maps v2](https://registry.opendata.aws/dataforgood-fb-forestsv2) by Meta and the World Resources Institute (CC BY 4.0, so they must stay credited in the game). `canopy.js` reads the heights of each tile straight out of the files in their public bucket, 1 to 3 MB in five requests, and keeps in SQLite only how much of each cell has trees of 3 m or more. Where there is none, the game grows a usual number of trees.

## Hospitals and clinics

`medical/` holds a list for each state (for now Tennessee and North Carolina), which `medical.js` serves. `tools/medical-list.js` makes them; do not edit them by hand:

```
node tools/medical-list.js TN NC
```

- Hospitals come from [CMS](https://data.cms.gov/provider-data/), the Medicare agency, community health centers from [HRSA](https://data.hrsa.gov/data/download), and all other clinics from [NPPES](https://download.cms.gov/nppes/NPI_Files.html), the national register of health care providers. All are public domain. Dentists, therapists, counsellors, chiropractors, imaging and labs are left out, and so are clinics inside schools.
- Each address is looked up among Overture's address points, or else with the Census geocoder, and then matched to the building there. Places without a fitting building, or probably run from somebody's home, stay on the list without `building`, and the game does not get them.
- NPPES keeps some clinics that have closed. In North Carolina and Illinois (listed before Tennessee), about three in four of its clinics have a health business at the same number and ZIP code in Overture, whether the entry is new or old, so leaving out old entries would not help.
- For another state, add its box with a `state` to `overture-regions.json` (which also makes the preload tool fetch it) and run the tool with its code.

## Guns

`guns.json` holds every gun's stats, and `guns.js` checks them when the backend starts. The game asks for them at the start of every run. To try values out, use the [admin site](#admin-site). To change what a gun starts out with, edit `guns.json` and the same stat in `../frontend/guns/`, which the game uses when there is no backend; a test fails if the two differ. `id` ties the two together, so never change it.

## Melee weapons

`melee.json` and `melee.js` do the same for melee weapons, whose copies are in `../frontend/items/`.

## Gear

`gear.json` and `gear.js` do the same for clothes, vests and backpacks, whose copies are in `../frontend/gear/`.

## Zombies

`zombies.json` and `zombies.js` do the same for the types of zombie, whose copies are in `../frontend/zombies/types/`.

## Admin site

A page in `admin/` with a slider for every stat of weapons, gear and zombies, served by `admin.js` on a port of its own. **It has no sign-in**: whoever reaches the port can change the game. See [`../deploy/README.md`](../deploy/README.md) for what guards it.

- What can be changed, how far, and the text beside it come from `STATS` in `guns.js`, `melee.js`, `gear.js` and `zombies.js`. A stat added there appears on the page by itself.
- Each `type` of weapon has a tab once there is a weapon of it; `WEAPON_TYPES` in `admin/admin.js` gives the tabs' names and order.
- The zombies on the cards are pictures, made from the game's models by `../frontend/tools/draw_zombies.gd`. Run it again after changing a model or adding a type.
- **Models** shows every decoration and world object in 3D (`admin/models.js`, `admin/model_viewer.js`) and saves versions of them (`variations.js`). The models come from a build. In a checkout, run `../frontend/tools/godot.sh --script res://tools/export_library.gd` first.
- **Map** shows the real map with every building changed by hand in red (`admin/map.js`): those in `buildings.json` and those changed in the game, as `all()` in `buildings.js` lists them. It draws the tiles the game's map comes from, and `admin/map_tile.js` reads them.
- **Buildings** makes a link that lets the device that opens it change buildings in the game (`keys.js`), and takes that back from all of them. `GAME_URL` is where the link leads. The changes themselves are in `building_details`, and each one ever made in `building_changes`, to be able to undo it.
- `tuning.js` keeps what differs from the `.json` files in the database, so a new build does not undo it, and a new number in a `.json` file does nothing for a stat that was changed on the site until it is reset there. Every change is kept in `tuning_changes`, and the page lists the last 50.
- The game's own copies do not follow. They count only when the backend cannot be reached.

## Players

`vitals.json` holds the health of each body part and the chance that it is hit, the maximum of each bar and how much thirst and hunger are lost a minute; `vitals.js` checks it. `loses` is what gets worse, in percent, once a limb has no health left. The game keeps a copy in `../frontend/player/player.gd` and `body_health.gd`, and a test fails if the two differ.

There are no accounts. The game makes up a random id of 32 hex digits and keeps it in the browser, so another browser or cleared site data is a new player. The game reports its own values and the backend only checks that they are in range, so a player could cheat. Players not seen for 90 days are forgotten when the server starts.

## Games

`games.js` makes them, and [decisions.md](../docs/decisions.md) says why each has its own version of the map. Whoever knows a game's id can join it. A game holds the place it started at, so ids must never be listed anywhere. Games not seen for 7 days are forgotten, with the map data only they used, when the server starts and once a day.

A new kind of map data goes in `extras`, where `server.js` makes `Games`. The older routes for tiles and their extras are still there for pages opened before there were games.

## Overture Maps

[Overture](https://overturemaps.org) adds what OpenStreetMap tiles lack: building use, height and floor count, buildings traced from imagery, fences and walls, businesses, and street objects such as traffic lights and crossings. `overture.js` uses [DuckDB](https://duckdb.org) (`~/.local/bin/duckdb`, or set `DUCKDB`) to read Overture's public files for an area and stores one row per thing, keyed by zoom 14 tile.

- Regions in `overture-regions.json` (for now Tennessee and North Carolina) are fetched ahead of time with `node tools/overture-preload.js`, in squares of 48 tiles. It takes about 25 s a square and skips squares already done, so it can be rerun after an interruption. On the VPS it runs as a one-off user unit: `systemd-run --user --unit=dead-frontier-overture-preload -p MemoryMax=1500M ... node tools/overture-preload.js`.
- Anywhere else, the first request for a tile answers `available: false` and fetches the 4 x 4 tiles around it in the background (about 30 s); later requests get the data. The game does without until then.
- Street objects were added later. When the server starts, it adds them to stored areas that lack them, one area at a time in the background, and leaves everything else in those areas alone. Tiles are served as before meanwhile. `overture_extras` lists the areas that are done. To add another kind of row later, do the same with a new name.

Settings come from the environment: `PORT`, `ADMIN_PORT`, `HOST` and `CACHE_DIR`. On the VPS it runs as the `dead-frontier-backend` user service; see `../deploy/`.
