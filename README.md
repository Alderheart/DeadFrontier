# Dead Frontier

A first-person zombie roguelike on real streets. Play it at https://zombies.foxxed.dev.

- [`frontend/`](frontend/) is the game, made with Godot 4.8 and GDScript. Its README covers controls, tests and builds.
- [`backend/`](backend/) is a small Node server. It serves the guns' stats and map data: OpenStreetMap vector tiles, kept on the server after the first download, the heights of the land, and address lookups for the admin menu.
- [`deploy/`](deploy/) holds the VPS setup: Caddy serves the web build on 127.0.0.1:8060 and sends `/api` to the backend on 127.0.0.1:8070. Both run as systemd user services, and a Cloudflare tunnel adds HTTPS.
- [`docs/`](docs/) explains the game: [how it fits together](docs/game-guide.md), [the design rules](docs/design-rules.md), [where files go](docs/folders.md) and [why it is built this way](docs/decisions.md). Read these first, and update them with your change.

Changes go through pull requests. Merging one into `main` builds the game on GitHub and puts it live a few minutes later; see [`deploy/README.md`](deploy/README.md).

Map data © OpenStreetMap contributors (ODbL), served via OpenFreeMap. Tree cover from the [High Resolution Canopy Height Maps v2](https://registry.opendata.aws/dataforgood-fb-forestsv2) by Meta and the World Resources Institute (CC BY 4.0), source imagery © 2016 Vantor. Land heights from the U.S. Geological Survey's 3D Elevation Program (public domain).
