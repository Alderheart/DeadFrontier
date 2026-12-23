# Dead Frontier backend

Serves map data and the weapons' stats for the game, and keeps how each player is doing. Needs Node 22 or newer, and no packages.

```
node server.js            # listens on 127.0.0.1:8070
```

| Route | What it returns |
| --- | --- |
| `GET /api/health` | `{ "ok": true }` |
| `GET /api/guns` | `{ "guns": [...] }`, each with `id`, `name`, `type`, `damage`, `magazine_size`, `power` and `accuracy` (both 1 to 10) and `ammo_type` |
| `GET /api/melee` | `{ "melee": [...] }`, each with `id`, `name`, `type`, `damage`, `length` (meters), `weight` (kilograms) and `damage_type` (`blunt` or `sharp`) |
| `GET /api/players/{id}` | `{ "vitals", "saved" }`: the maximum of `health`, `energy`, `thirst` and `hunger` and how fast the last two run down, then the player's own values, or null for a new player |
| `PUT /api/players/{id}` | Saves `{ "health", "energy", "thirst", "hunger" }` |
| `GET /api/tiles/14/{x}/{y}.pbf` | An OpenStreetMap vector tile with buildings and roads (zoom 14 only), gzipped |
| `GET /api/geocode?q=...` | `{ "lat", "lon", "name" }` for an address, or 404 |
| `GET /api/entrances/14/{x}/{y}.json` | Doors and single trees marked in OpenStreetMap, from Overpass |
| `GET /api/overture/14/{x}/{y}.json` | Overture buildings (use, height, floors; outlines of ones OpenStreetMap lacks), fences, businesses, and street objects (`street`) |
| `GET /api/medical/14/{x}/{y}.json` | Buildings in the tile that are hospitals or clinics: a point inside each, `kind` (`hospital` or `clinic`), `type` and name |
| `GET /api/medical?state=IL&city=Springfield&kind=hospital` | `{ "places": [...] }`, every hospital and clinic on the lists, with name, type, address and building. Leave out what you do not want to filter by |
| `GET /api/canopy/14/{x}/{y}.json` | Percent tree canopy on a 30 x 30 grid over the tile (USFS NLCD Tree Canopy Cover, contiguous US only), which sets how many trees grow |

Everything fetched is kept in one SQLite database, `cache/backend.sqlite`, through `store.js` (Node's built-in `node:sqlite`). Tiles come from [OpenFreeMap](https://openfreemap.org) and are kept for 30 days, so each one is downloaded once for all players; if OpenFreeMap is down, older tiles are still served. Address lookups go to Nominatim (at most one a second, as its rules ask), with Photon as a backup.

Tree canopy comes from the USDA Forest Service's [NLCD Tree Canopy Cover](https://data.fs.usda.gov/geodata/rastergateway/treecanopycover/) (public domain, 30 m pixels), sampled through its public image service in one request per tile and kept in SQLite (`canopy.js`). Outside the contiguous US there is none, and the game uses its base tree density.

## Hospitals and clinics

`medical/` holds a list for each state (for now Illinois and North Carolina), which `medical.js` serves. `tools/medical-list.js` makes them; do not edit them by hand:

```
node tools/medical-list.js IL NC
```

- Hospitals come from [CMS](https://data.cms.gov/provider-data/), the Medicare agency, community health centers from [HRSA](https://data.hrsa.gov/data/download), and all other clinics from [NPPES](https://download.cms.gov/nppes/NPI_Files.html), the national register of health care providers. All are public domain. Dentists, therapists, counsellors, chiropractors, imaging and labs are left out, and so are clinics inside schools.
- Each address is looked up among Overture's address points, or else with the Census geocoder, and then matched to the building there. Places without a fitting building, or probably run from somebody's home, stay on the list without `building`, and the game does not get them.
- NPPES keeps some clinics that have closed. In both states, about three in four of its clinics have a health business at the same number and ZIP code in Overture, whether the entry is new or old, so leaving out old entries would not help.
- For another state, add its box with a `state` to `overture-regions.json` (which also makes the preload tool fetch it) and run the tool with its code.

## Guns

`guns.json` holds every gun's stats, and `guns.js` checks them when the backend starts. The game asks for them once per page load. To change a stat, edit `guns.json` and the same stat in `../frontend/guns/`, which the game uses when there is no backend; a test fails if the two differ. `id` ties the two together, so never change it.

## Melee weapons

`melee.json` and `melee.js` do the same for melee weapons, whose copies are in `../frontend/items/`.

## Players

`vitals.json` holds the maximum of each bar and how much thirst and hunger are lost a minute; `vitals.js` checks it. The game keeps a copy in `../frontend/player/player.gd`, and a test fails if the two differ.

There are no accounts. The game makes up a random id of 32 hex digits and keeps it in the browser, so another browser or cleared site data is a new player. The game reports its own values and the backend only checks that they are in range, so a player could cheat. Players not seen for 90 days are forgotten when the server starts.

## Overture Maps

[Overture](https://overturemaps.org) adds what OpenStreetMap tiles lack: building use, height and floor count, buildings traced from imagery, fences and walls, businesses, and street objects such as traffic lights and crossings. `overture.js` uses [DuckDB](https://duckdb.org) (`~/.local/bin/duckdb`, or set `DUCKDB`) to read Overture's public files for an area and stores one row per thing, keyed by zoom 14 tile.

- Regions in `overture-regions.json` (for now Illinois and North Carolina) are fetched ahead of time with `node tools/overture-preload.js`, in squares of 48 tiles. It takes about 25 s a square and skips squares already done, so it can be rerun after an interruption. On the VPS it runs as a one-off user unit: `systemd-run --user --unit=dead-frontier-overture-preload -p MemoryMax=1500M ... node tools/overture-preload.js`.
- Anywhere else, the first request for a tile answers `available: false` and fetches the 4 x 4 tiles around it in the background (about 30 s); later requests get the data. The game does without until then.
- Street objects were added later. When the server starts, it adds them to stored areas that lack them, one area at a time in the background, and leaves everything else in those areas alone. Tiles are served as before meanwhile. `overture_extras` lists the areas that are done. To add another kind of row later, do the same with a new name.

Settings come from the environment: `PORT`, `HOST` and `CACHE_DIR`. On the VPS it runs as the `dead-frontier-backend` user service; see `../deploy/`.
