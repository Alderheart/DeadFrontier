# Dead Frontier backend

Serves map data for the game. Needs Node 22 or newer, and no packages.

```
node server.js            # listens on 127.0.0.1:8070
```

| Route | What it returns |
| --- | --- |
| `GET /api/health` | `{ "ok": true }` |
| `GET /api/tiles/14/{x}/{y}.pbf` | An OpenStreetMap vector tile with buildings and roads (zoom 14 only), gzipped |
| `GET /api/geocode?q=...` | `{ "lat", "lon", "name" }` for an address, or 404 |

Tiles come from [OpenFreeMap](https://openfreemap.org) and are kept in `cache/tiles` for 30 days, so each one is downloaded once for all players. If OpenFreeMap is down, older cached tiles are still served. Address lookups go to Nominatim (at most one a second, as its rules ask), with Photon as a backup, and are cached in `cache/geocode`.

Settings come from the environment: `PORT`, `HOST` and `CACHE_DIR`. On the VPS it runs as the `dead-frontier-backend` user service; see `../deploy/`.
