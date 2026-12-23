# Dead Frontier backend

Serves map data and the stats of weapons, gear and zombies for the game, keeps how each player is doing, and runs the admin site where the stats are changed. Needs Node 22 or newer, and no packages.

```
node server.js            # the game's part on 127.0.0.1:8070, the admin site on 127.0.0.1:8071
```

| Route | What it returns |
| --- | --- |
| `GET /api/health` | `{ "ok": true }` |
| `GET /api/guns` | `{ "guns": [...] }`, each with `id`, `name`, `type`, `damage`, `magazine_size`, `power` and `accuracy` (both 1 to 10), `ammo_type`, `fire_interval` and `reload_time` (seconds) and `hearing_range` (meters) |
| `GET /api/melee` | `{ "melee": [...] }`, each with `id`, `name`, `type`, `damage`, `power` (1 to 10), `length` (meters), `weight` (kilograms), `damage_type` (`blunt` or `sharp`) and `hearing_range` (meters) |
| `GET /api/gear` | `{ "gear": [...] }`, each with `id`, `name`, `type` (where it is worn) and `protection` (percent less damage) |
| `GET /api/zombies` | `{ "zombies": [...] }`, one for each type, with `id`, `name` and the stats in `zombies.js` |
| `GET /api/players/{id}` | `{ "vitals", "saved" }`: the maximum of `health`, `energy`, `thirst` and `hunger` and how fast the last two run down, then the player's own values, or null for a new player |
| `PUT /api/players/{id}` | Saves `{ "health", "energy", "thirst", "hunger" }` |
| `GET /api/tiles/14/{x}/{y}.pbf` | An OpenStreetMap vector tile with buildings and roads (zoom 14 only), gzipped |
| `GET /api/geocode?q=...` | `{ "lat", "lon", "name" }` for an address, or 404 |
| `GET /api/entrances/14/{x}/{y}.json` | Doors and single trees marked in OpenStreetMap, from Overpass |
| `GET /api/overture/14/{x}/{y}.json` | Overture buildings (use, height, floors; outlines of ones OpenStreetMap lacks), fences, businesses, and street objects (`street`) |
| `GET /api/canopy/14/{x}/{y}.json` | Percent tree canopy on a 30 x 30 grid over the tile (USFS NLCD Tree Canopy Cover, contiguous US only), which sets how many trees grow |

Everything fetched is kept in one SQLite database, `cache/backend.sqlite`, through `store.js` (Node's built-in `node:sqlite`). Tiles come from [OpenFreeMap](https://openfreemap.org) and are kept for 30 days, so each one is downloaded once for all players; if OpenFreeMap is down, older tiles are still served. Address lookups go to Nominatim (at most one a second, as its rules ask), with Photon as a backup.

Tree canopy comes from the USDA Forest Service's [NLCD Tree Canopy Cover](https://data.fs.usda.gov/geodata/rastergateway/treecanopycover/) (public domain, 30 m pixels), sampled through its public image service in one request per tile and kept in SQLite (`canopy.js`). Outside the contiguous US there is none, and the game uses its base tree density.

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
- Weapons are in sections by their `type`; `WEAPON_TYPES` in `admin/admin.js` gives the sections' names and order.
- The zombies on the cards are pictures, made from the game's models by `../frontend/tools/draw_zombies.gd`. Run it again after changing a model or adding a type.
- `tuning.js` keeps what differs from the `.json` files in the database, so a new build does not undo it, and a new number in a `.json` file does nothing for a stat that was changed on the site until it is reset there. Every change is kept in `tuning_changes`, and the page lists the last 50.
- The game's own copies do not follow. They count only when the backend cannot be reached.

## Players

`vitals.json` holds the maximum of each bar and how much thirst and hunger are lost a minute; `vitals.js` checks it. The game keeps a copy in `../frontend/player/player.gd`, and a test fails if the two differ.

There are no accounts. The game makes up a random id of 32 hex digits and keeps it in the browser, so another browser or cleared site data is a new player. The game reports its own values and the backend only checks that they are in range, so a player could cheat. Players not seen for 90 days are forgotten when the server starts.

## Overture Maps

[Overture](https://overturemaps.org) adds what OpenStreetMap tiles lack: building use, height and floor count, buildings traced from imagery, fences and walls, businesses, and street objects such as traffic lights and crossings. `overture.js` uses [DuckDB](https://duckdb.org) (`~/.local/bin/duckdb`, or set `DUCKDB`) to read Overture's public files for an area and stores one row per thing, keyed by zoom 14 tile.

- Regions in `overture-regions.json` (for now Illinois and North Carolina) are fetched ahead of time with `node tools/overture-preload.js`, in squares of 48 tiles. It takes about 25 s a square and skips squares already done, so it can be rerun after an interruption. On the VPS it runs as a one-off user unit: `systemd-run --user --unit=dead-frontier-overture-preload -p MemoryMax=1500M ... node tools/overture-preload.js`.
- Anywhere else, the first request for a tile answers `available: false` and fetches the 4 x 4 tiles around it in the background (about 30 s); later requests get the data. The game does without until then.
- Street objects were added later. When the server starts, it adds them to stored areas that lack them, one area at a time in the background, and leaves everything else in those areas alone. Tiles are served as before meanwhile. `overture_extras` lists the areas that are done. To add another kind of row later, do the same with a new name.

Settings come from the environment: `PORT`, `ADMIN_PORT`, `HOST` and `CACHE_DIR`. On the VPS it runs as the `dead-frontier-backend` user service; see `../deploy/`.
