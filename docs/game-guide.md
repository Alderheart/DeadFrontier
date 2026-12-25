# Game guide

How the game fits together. For what it should be like, see [design-rules.md](design-rules.md); for why it is this way, [decisions.md](decisions.md).

## The short version

You are dropped on a real street. The map streams in around you from OpenStreetMap and Overture data, on the real hills of the place where the USGS has measured them. Zombies stand about outdoors and wait unseen in buildings until they see you or hear your gun. When you die, the run is over.

```mermaid
flowchart LR
  OFM[OpenFreeMap, Overpass, Overture, USGS] --> BE[backend<br/>server.js, overture.js]
  BE <--> DB[(SQLite<br/>store.js)]
  US[CMS, HRSA, NPPES] -->|medical-list.js| BE
  BE -->|/api/guns, /api/melee, /api/gear, /api/zombies| P
  A[Admin site<br/>admin.js] -->|changes stats| DB
  P <-->|/api/players| BE
  BE -->|/api| ML[MapLoader<br/>downloads tiles]
  ML --> T[Town<br/>streams the world]
  T --> WM[WorldMap<br/>what is where]
  WM --> MC[MapChunk<br/>meshes, colliders, navmesh]
  T --> MC
  M[main.gd<br/>runs the game] --> H[Horde<br/>fills the chunks]
  T -->|chunk_built| H
  H --> Z[Zombies]
  GS -->|runs, with others there| H
  P <-->|GameLink| GS[Game server<br/>one for each game]
  BE -->|starts| GS
  T -->|find_path| Z
  P[Player] -->|hear| Z
```

## Frontend

Files are grouped by what they are about: `main/`, `player/`, `zombies/`, `guns/`, `items/`, `gear/`, `map/`, `vehicles/`, `interactions/`, `audio/` and `ui/` in `frontend/`. See [folders.md](folders.md).

### Sound

Each run owns a `GameSound`. It follows the player's hands for reloads and swings and measures distance walked for footsteps. Indoor floors, pavement (including sidewalks and driveways) and soft ground each have three takes per foot. Crouching lowers the steps. Jumping suspends them until a single landing sound. Wind comes in short gusts with quiet gaps. Nearby building bounds reduce the level, and entering a building or vehicle fades the gust out. It uses separate random numbers for pitch and sample choices so playing a sound cannot change the run.

Shots from friends use the power already sent for the flash. Hits, falling bodies and nearby pursuers play in 3D relative to the camera. Zombie hearing still runs separately, including when the sound slider in Settings is at zero. For new guns, add the matching ID to `GameSound.SHOTS` and record any new [sound sources](sound-sources.md).

### A run: `main.gd`

Starts a run, joins its game server and handles death. It asks the backend for a game (`ServedGame`), loads the tiles around the start, picks a spot on the nearest road, and waits for the first chunks. A restart reloads the scene but keeps the world already read (`_last_world`), when the new game has the same map.

**A game** is a world that several people can be in. The backend (`games.js`) picks its seed, the place positions are measured from, and which version of every map tile it uses, so everyone in it builds the same streets. Its id is in the page's address as `game`: opening that address elsewhere joins it, and reloading comes back to it. A new run, or going to another place, starts a new game. Without a backend the phone picks a seed by itself. See [multiplayer.md](multiplayer.md).

Everything random comes from `run_seed`, which is the game's. Each chunk's zombies are seeded by the run and the chunk, so a seed replays the same run on the same map. Furniture is seeded by the run and the building, and corpses by the run and their place. Trees, made-up sidewalks, doors and rooms depend only on the place, so they are the same in every run, even one that starts at another address.

### Playing together: `online/`

Everyone in a game sees the others and fights the same zombies, and the server keeps what each player has and how they are. [multiplayer.md](multiplayer.md) says what comes next.

- **The game server** is this same project without a screen (`server.tscn`, `GameServer`), in one process for each game. The backend starts it when the first phone connects (`rooms.js`), and it ends itself a minute after the last one leaves, or a few seconds if the run is over. It builds the same streets, around every player: `Town.followed` holds them, while `Town.player` is the one whose screen it is and is empty on the server.
- **Moving:** the phone moves its own player at once and tells the server, which refuses what is too fast or goes through a wall and puts the player back. If you make players faster, raise `GameServer.MAX_SPEED`. If you change what stops a player, change `GameServer.SOLID`.
- **Seeing others:** `OtherPlayer` shows them 0.15 s late, or up to 0.5 s when messages come unevenly, which hides that. A new thing to wear, hold or do shows on others only when it is in `look_of()` or `Wire.Pose`.
- **Zombies** run on the server alone (`ServerCombat`), and go after `StandIn`s, which pass what happens to them on to their phones. A phone is told of the zombies near its player and makes a `Zombie` for each, moved by a `ZombiePuppet`: with `remote` set it does not think, and hits do nothing to it. What a zombie's body does goes through `Zombie.perform()`, as phones are only told about those acts. A new act must be in `Act`, and a new number that differs between zombies in `ServerCombat._introduce()`.
- **Attacks:** the phone works out what its player hit, as only it knows what they saw, and shows the flash and blood at once. The server checks that it can have been (weapon, pace, distance, walls), and does the damage with its own numbers.
- **Items and the bars** are kept by `ServerPlayer`, and the server's word counts. The phone acts at once by the same rules (`Belongings`, `Condition`) and says so with `Player.acted`, so normally nothing comes back. If the server refuses, it sends everything anew. So change what the player carries only through `Player` (`move_item()`, `turn_item()`, `hold()`, `reload()`), and give things on the server (`ServerPlayer.give()`); anything put straight into `Player.items` is gone at the next refusal. A new thing to do with items needs a case in `ServerPlayer.act()`. Treatment and eating or drinking go through `Player.treat()` and `Player.consume()` respectively.
- **Inviting:** the settings send the page's address (`Invitation`). Someone who opens it later is sent on to the game the group is in by then (`/newest`, `Games.newest()`), and begins beside a friend (`GameServer._place_for()`). The name is `PlayerName`, and travels with the look.
- **Coming back:** the server knows everyone who has been in the game by their `key`, which stays the same when the page is reloaded, and gives them back their place and what they had, also when they are dead. A server that has just started believes the phone (`START`).
- **Pausing:** a menu stops the game only for someone alone in it. With others there it goes on, and `Player.busy` keeps the player still.
- **Dying:** the dead watch the nearest living player (`main._watch()`), and once all are dead the server makes the next game, which everyone's restart joins (`ServedGame.go_on_to()`). It waits half a minute for someone alive whose connection was lost.
- **Builds:** only phones and servers of the same build play together, as another build may have other walls. `export_web.sh` writes which one it is into `online/build.txt`.
- **A bad connection:** when the server has said nothing for about 0.3 s, `GameLink.is_on_its_own()` is true and the zombies on the phone think for themselves (`ZombiePuppet.alone`), except that they hurt nobody. When the server is heard again they slide to where it has them. After 1 s the screen says "Bad connection", and after 5 s (`QUIET`) the game stands still. With every move the phone says how much it has heard, so the server knows when a phone cannot show what goes on. Then it spares that player (`GameServer._spare()`), and allows for where the phone showed the zombies it hit. A player's reloads and bars go by how long their phone's game has run, not by the server's clock, so what a stall delivers all at once counts as if it had come in time.
- **Healing:** if a message cannot be sent, or a phone's moves are ignored for good, the server closes the connection and the phone comes back afresh. A phone that hears of a zombie it does not have asks for it (`WHO`), and drops one the server no longer speaks of. So a new kind of message need not be repeated, but what it changes must also be told to someone who comes back.
- **Alone:** if the server cannot be reached at the start, the phone runs its own zombies for the whole run. If the connection is lost later, the game stands still, after the 5 s above, while `GameLink` tries for 25 seconds, and then the phone takes over (`Horde.take_over()`).
- **On a browser**, a socket can open between two steps, before `poll()`. Do not wait to see its state change.

To try it on one computer: `frontend/tools/export_web.sh`, then run the backend with `GAME_SERVER="<path>/frontend/build/server/DeadFrontierServer.x86_64 --headless"`, and open the same address, with its `game`, in two windows.

### The map

| Part | Its job |
| --- | --- |
| `MapLoader` | Downloads tiles and their extras, as the backend fixed them for this game. Without a backend it goes to OpenFreeMap directly, and there are no extras |
| `VectorTile` | Decodes a tile |
| `WorldMap` | Knows what is where: buildings, doors, roads, water, trees, fences. No nodes and no drawing |
| `Terrain` | Knows how high the ground is: the land as the map tiles give it, levelled around buildings. Also how high each building's floor is, and how flat things are laid on a slope. It is `WorldMap.ground` |
| `HousePlan` | Lays out one building: rooms, inner walls and stairs on each floor. The rules it follows are in `HouseRules` |
| `Windows` | Where a house's windows go, by the room behind each wall, and how any building's are drawn |
| `FlatPlan` | Sketches a block of flats for `HousePlan`: hallways, repeated homes and their windows. Its rules are in `FlatRules` and [apartments.md](apartments.md) |
| `Furniture` | Furnishes one building's rooms, once it has a plan. Which furniture may go in which rooms is in `FurnitureRules` |
| `RoofMaker` | Makes one building's roof from its outline: pitched, or flat for shops and the like |
| `Porch`, `Steeple` | What can be built onto any single building: front steps, columns with a gable, and a steeple. They are drawn with `PartMaker`, which makes boxes and columns in a frame along a wall, for other parts to come |
| `Frontage` | Draws shop fronts, awnings and cornices on the front of any building |
| `WallTrim` | Draws stone bands, loading doors, steel doors, the edge of flat roofs and the air conditioners on them |
| `HouseTrim` | Draws chimneys, gutters, shutters, fire escapes and air conditioners in windows |
| `Decay` | Says how worn each building is, finds places for holes in its walls and draws their edges and rubble |
| `Shelter` | Draws roofs on posts and says where the posts are |
| `Grounds` | Parking lots, fences and things like dumpsters and playgrounds around buildings, put by hand or made up |
| `Decorations` | Picks shop fronts, windows, steeples, porches and the like for buildings that nobody set by hand |
| `StreetObjects` | Turns the map's points for traffic lights, stop signs, crosswalks, benches and so on into objects at the kerb, a tile at a time |
| `LaneLines` | Makes up the lines painted along streets, a tile at a time. Its rules are at the top of the file |
| `CurbMaker` | Makes up the curbs along streets, a tile at a time, lowered where paths and driveways come out. Its rules are at the top of the file |
| `StreetFurniture` | Makes up benches along city streets and trash cans at some of their intersections. Its rules are at the top of the file |
| `PowerLines` | Makes up power poles along streets and the cables between them, a tile at a time. Its rules are at the top of the file |
| `SidewalkMaker` | Lays out the sidewalks of a tile: mapped ones, and made-up ones that join crosswalks where the map has none. Its rules are at the top of the file |
| `SidewalkSlabs` | Cuts those sidewalks into slabs that lie side by side, which chunks draw |
| `DrivewayMaker` | Makes up driveways from houses to the street where the map has none, a tile at a time, and decides which garage each leads to. Its rules are at the top of the file |
| `GarageMaker` | Finds room for a garage in a house, and picks its door and the cars in it |
| `BackyardMaker` | Makes up backyards behind houses that stand alone, a tile at a time: fence, patio or porch, pool and garden. Its rules are at the top of the file |
| `YardArt` | Draws a chunk's fences, porches, patios and pools. A fence is copied from ready-made panels and posts, whose shapes are cut to fit the boards painted in `yard.png` |
| `Cars` | Picks broken-down cars for the streets: which kind, its color and how it stopped, and whether it has room |
| `PlaceSeed` | Random numbers fixed to a place on Earth, for everything made up |
| `Loot` | Marks in a mesh what can be looted, for `loot.gdshaderinc` to highlight in yellow: furniture named in `FurnitureRules`, and the trunks of cars |
| `Containers` | What can be searched from where someone stands, and what is in it. [looting.md](looting.md) explains it |
| `Searching` | Lets the player search what they look at. The `Inventory` shows it, and with a game server `ServerLoot` decides what is found |
| `TreeKit` | Grows a tree from its seed: trunk, limbs, twigs, and leaves at their ends. A kind of tree is a recipe in `SPECIES`, and `MIX` says which kinds grow where |
| `Foliage` | The ready-made clumps and boughs of leaves that `TreeKit` copies into place |
| `Grove` | Grows the meshes of one chunk's trees, a few trees at a time |
| `PlantBed` | Grows one chunk's low plants: where they stand and what they look like, by the kind of ground (`GROUNDS`) |
| `FlatMap` | Draws ground, streets and buildings as flat triangles, for the minimap and the full map |
| `MapChunk` | Builds one 64 m square of it: meshes, colliders, navmeshes, minimap |
| `FarView` | Shows the map past the chunks that are built, out to the fog: which far cells there are, and which chunks their shaders leave out |
| `FarCell` | Builds one 256 m square of that: roads and land as one mesh, and as another a flat card for each tree and each part of a building. Near the player its buildings are plain shapes too |
| `FarLook` | Works out the colors of the far view from the pictures that the same things are drawn with nearby |
| `Town` | Decides which chunks exist, reads tiles, furnishes buildings, finds paths |
| `MeshBuilder` | Merges triangles into one mesh |
| `FrameBudget` | Spreads slow work over frames |

- **Coordinates:** meters from the starting place, X east and Z south. On the ground, `Vector2(x, y)` means world `(x, z)`. Real places are multiplied by `WorldMap.SCALE`.
- **Hills:** each map tile comes with the real heights of its land (`elevation`, from the USGS), and `Terrain` makes the ground from them. Heights count from the land at the game's starting place (`Terrain.datum`, which the backend puts on the game as `ground`), so a run starts near 0, and they are multiplied by `WorldMap.SCALE` like everything else. Outside the United States, or without a backend, there are none, and a game whose `ground` the backend could not tell in time ignores those of its tiles: `is_level()` is true, the ground is `Town`'s one big plane as it always was, and every height below is 0.
  - **The ground is triangles**, on a lattice of 4 m that is counted from the starting place, 16 squares to a chunk. `Terrain.at()` is the height on those triangles, so what is drawn, what stops bullets and where people stand are the same surface. Each chunk draws its own piece (`Ground`), which is also its collider.
  - **A building stands level.** `floor_of(id)` is the height of its ground floor, and buildings that share a wall share it, because their walls, roofs and upper floors are worked out as one row. Around a building the ground is levelled to the lowest floor near it, and eases back to the land over a few meters, so the ground never comes up through a floor. It can be lower than a floor, so inside a building ask `under()` or `floor_of()` and not `at()`. Outer walls go on down to the lowest ground along them (`drop_along()`), with a block under each door to step on.
  - **How things get their height:** a building's meshes are made as if it stood at 0 and then lifted (`MeshBuilder.raise()`), which also writes the floor's height into the mesh (`CUSTOM0`), because the wall and roof shaders need heights above the floor. Its colliders hang on a body at that height. Flat things outdoors, such as roads, sidewalks, paint, water and lawns, are made flat and then laid on the ground by `Terrain.drape()`, which cuts their triangles along the ground's own. Things that stand, such as trees, cars, poles and crates, are lifted whole to `under()` of their spot.
  - **People have no gravity:** the player and zombies take their height from `Town.height_at()` each step, which is the ground or the floor plus whatever `HousePlan` and `Porch` add. So the ground is not on the layer that stops people, and paths are still found flat.
  - **Not settled yet** applies here too: a chunk's lattice and a row's floor are kept for good only once the tiles around are read (`forget_unsettled()`).
  - **What it does not do:** bridges and overpasses dip to the land under them, as the heights are of bare earth. A row of buildings on a steep street stands on one level instead of stepping down. A pool is lifted whole, so on a slope one side of its rim is in the ground. A car that is driven leans with the hill only in its model.
- **Order matters:** a chunk is built only when every tile within `CHUNK_MARGIN` of it has been read, because doors depend on nearby roads and paths. Results that depend on neighbours are kept only once those tiles are in (`_settled`).
- **Seams:** neighbouring chunks' navmeshes join only where their edges match exactly, so points on a shared edge go through `WorldMap.seam_point()`. A mismatch in a hall cuts a house in two for zombies.
- **Failed bakes:** Godot cannot bake about one square in 500 as it is, and would leave it without paths. `MapChunk._bake()` tries again a centimeter further from everything, so bake navmeshes through it.
- **Owners:** a building can cross chunks. The chunk holding its middle builds it (`owners`).
- **No freezes:** the browser build has no threads, so anything slow stops the picture. A loop over a whole tile in `add_tile()` or one of its makers checks the `FrameBudget` after every item, and a big list is emptied with `FrameBudget.empty()`, because even letting go of one takes long. A chunk is built from many small jobs, a step a frame, so give a new part a job of its own. The navmesh is baked in four parts (`NAV_PARTS`), which join like chunks do.
- **Not settled yet:** what is worked out about a chunk before the tiles around it are in may still change. `WorldMap` keeps it in the `_..._for_now` caches until the next tile has been read. Without them, a big building at the edge is planned and furnished again at every question about it.
- **Loading a run:** `main.gd` covers everything with the `LoadingScreen` until the player can play. Someone who came by a link asks the game server for their place first (`ASKING_TIME`), so that only the streets there are built. `Town.build_around()` lets a frame be drawn after each chunk, which moves the bar and has the browser prepare shaders meanwhile.
- **Shaders in the browser:** `web/late_shaders.js` stands between Godot and WebGL. A shader program is prepared only once something is drawn with it, and in the background where the browser can. What it draws is left out of the picture until then, also during play, and `main.gd` waits for all of them before a run starts. Things of the 3D scene may be left out because they are drawn again each frame; what is drawn once and kept, such as the sky's light or the full map, waits for its shader instead. So do not draw 3D things only once (`UPDATE_ONCE`). It answers Godot's questions about a program from its source, so look at the game in a browser after a Godot upgrade.
- **First drawing:** WebGL prepares a shader when it is first drawn, which can take 0.4 seconds. `Town.warm_up()` draws every material in `_materials` once while the game loads, so put a new one there. Other effects go in `WarmUp` in `main.tscn`. Things in either need `extra_cull_margin`, or a camera that looks elsewhere skips them.
- **The far view:** `Town` builds only the chunks next to the player (`LOAD_RING`), however far the player wants to see. Past them the same map is drawn by `FarView`, in squares of 4 by 4 chunks (`FarCell`): one mesh of roads, water and land in plain colors, and one of flat cards for trees and buildings, which `far_cards.gdshader` turns to the camera. Nothing in a cell can be walked into and nobody is there. Zombies, things to find, fences, cars, poles and all else that is small come with the chunk.
  - **Handing over:** a cell holds the things of all its chunks for good, and every vertex says which chunk it belongs to (`UV2`). `FarView` tells the shaders which chunks are built (`far_hidden.gdshaderinc`), and they leave those out. So a chunk and its far version swap in the very frame that `Town` adds or frees the chunk (`chunk_built`, `chunk_freed`), with nothing to make or throw away then. For that a far building must be what the chunk will build: its walls, wings and roof come from the same code (`WallFinishes`, `WorldMap.tops_from_afar()`, `RoofMaker`). Only its windows are a pattern.
  - **Flat from 200 m:** Mark wants far buildings and trees flat. A building's card is a box under a roof, one for each block of the roof, and the shader draws on it what that box looks like from where the camera is: the two walls that face it, each lit its own way, and the outline of the roof. Nearer than `FarView.FLAT_FROM` a card that turns with the player looks wrong, so the cells around the player are `solid`: their mesh of land also has the buildings as bare walls under a roof, as the chunk will build them. Which of the two is drawn goes by how far off a building's chunk is, and both shaders ask the same question (`is_flat()` in `far_hidden.gdshaderinc`), so it is always one and never both. `FarView` makes a cell over when it comes near or is left behind. Steeples are thin and stay shapes everywhere.
  - **Without planning rooms:** a plan takes milliseconds and the far view shows hundreds of buildings, so nothing it asks may call `plan_of()`. `tops_from_afar()` knows which parts of a house have a floor above from the plan's first step alone (`HousePlan.foresee()`).
  - **On hills:** a cell has ground of its own for each chunk, as the one plane is hidden there. It is the land on a lattice of 16 m (`Terrain.FAR_STEP`) and not levelled for buildings, which would take a lattice for every chunk in sight. Roads, water and land are draped on that, trees stand on it, and a building stands at its `floor_of()`, with walls and cards that go on down to the ground at its corners. The near and the far ground differ by a little where one takes over, so each chunk's far ground has strips hanging from its sides (`GROUND_SKIRT`) that close the gap.
  - **When it is made:** a few jobs a frame, and only in frames in which `Town` builds and prepares nothing, nearest cell first. A cell waits for the map tiles under it, which `Town._plan()` asks for after its own. `FirstPerson` keeps the fog in front of whatever is still missing (`FarView.built_to()`).
  - **Its colors** are not picked: `FarLook` works each out from the picture and by the rule of the shader that draws the same thing nearby. From far off that shader reads the small copies of its picture, whose smallest is the picture's average, so the rule is the shader's own for that one pixel. In this renderer (Compatibility), what a shader writes to `ALBEDO` is taken for a color as a picture stores it and turned into light afterwards, so the averages are of stored colors and not of light.
- **Building ids:** a building's id is its index in `WorldMap.buildings`. It is also written into the mesh (`UV.y`), which is how the shaders know which building the player is in.
- **Houses:** `WorldMap.plan_of(id)` gives a building's plan, or null when it is one open space, and `kind_of(id)` says which layout it gets. `walls_of()` gives only the outer walls; `walls_on(id, level)` gives all of a floor's. Planning is slow, so it is done ahead of the player, a bit each frame. See [houses.md](houses.md).
- **Hospitals and clinics:** the backend has real lists of them (`backend/medical/`), with a point inside each building. `WorldMap.facts_of(id).medical` is `"hospital"`, `"clinic"` or empty, and `name` is the real name. The list wins over what the map calls a building. They are laid out like offices for now.
- **Details picked by hand:** what Mark picks for a building in the admin menu (`BuildingPage`) is kept by the backend and comes with the map tile, so nothing is asked for building by building. `BuildingDetails.FIELDS` lists what there is. A type someone picked replaces the map's in `WorldMap.facts_of()`, so everything that follows from it needs no change; `map_says` keeps the map's own word. What walls depend on (`shapes`) is fixed for a game, like the map. The rest is always the newest (`saved_details()`) and is drawn anew by `Town.repaint()`. It may differ between phones, so nothing the server decides may read it.
- **Places made by hand:** `backend/buildings.json` holds the same details for real buildings we matched ourselves, and is where a run starts by default (`location` in `main.gd`). What Mark picks in the game counts instead. It can also have `paths` and `sidewalks` that the map lacks, drawn as lines of [lon, lat], and the `outline` of a whole building that it lacks (`WorldMap._add_missing_buildings()`). Before giving one, check every map tile around the place, as the next tile may have the building. A building that is really several, such as a church with classrooms built on, is best split: each part is a building of its own, with its `outline` and `part_of`, a point in the map's building, which goes. No door leads from one part to another. The game treats such sidewalks as mapped ones, so `SidewalkMaker` lines them up with the street. `WalkwayMaker` lays walkways and paths after the sidewalks and before the driveways, which keep off them.
- **Decorations:** what is drawn on a building comes from `WorldMap.look_of(id)`: what was picked for it, over what `Decorations` gives its kind. Those in `buildings.json` are marked `by_hand` by the backend and get nothing from `Decorations`. Porches it gives are made while the tile is read (`_made_porches`), because walkways and driveways depend on them.
- **Deterioration:** `Decay.wear_of(world, id)` depends on the place, never on the run. The shaders read it from the alpha of the colors of walls and roofs, so whatever is drawn in those meshes needs a color from `Decay.outside_of()`, or full alpha for no wear. Holes in walls come with `WorldMap.windows_on()`, so walls, bullets, sight and furniture deal with them as with open windows, on the server too. Buildings of `fixed_plans` have no wear.
- **Around buildings:** the fields `lots`, `bays`, `fences`, `objects`, `canopies` and `pavilions` of a place in `buildings.json` are lines and spots of [lon, lat]. `Grounds.put()` reads them before driveways, backyards and power poles are made, so all of those keep off. The roads of the game are wider than real ones here and there, so compare such lines with `WorldMap.roads_in()` before trusting an aerial photo. `gone` takes a building off the map, also one that Overture has, that is no longer there. What `Grounds.make_up()` finds for other buildings are only places, which `objects_in()` thins out as it does benches.
- **Porches:** `WorldMap.porch_of(id)` is what stands before a front door that was put by hand, or that `Decorations` gave a porch: steps, columns or both. The floor inside stays on the ground, so there are two steps down behind the door, and the doorway is cut higher (`door_top` of its wall). `Town.height_at()` lifts whoever stands on one, and its columns and railings have colliders and navmesh holes.
- **Furniture:** `WorldMap.furniture_of(id)` gives the pieces and solid parts on each floor. Chunks make the colliders and navmesh holes. `Town` draws the meshes, and only for the building the player is in. `WorldMap.begin_run()` clears it for a new seed, because a restart keeps the map. A garage that stands apart has furniture but no plan, so ask for the furniture itself rather than for `plan_of()`.
- **Windows:** `WorldMap.windows_on(id, level)` gives them for any building. Houses get theirs from `Windows.ROOMS`; another kind of building fills `HousePlan.windows` while it is planned, or gets those picked for it (`windows` in `BuildingDetails`). They depend on the place and never on the run, so furniture and paintings make way for them and not the other way round. They are drawn on whole walls, with no hole or collider. Those with `open` are holes in the wall: `MapChunk._add_wall()` cuts them, and leaves a `Panes` body that stops people and blows, and a `Blinds` body that stops zombies' sight. Town furnishes the buildings within `FURNISHED_TO` so that their rooms can be seen from outside.
- **Floors:** `level` 0 is the ground, and each one is `HousePlan.FLOOR_HEIGHT` higher. The floor is written into the mesh too (`UV.x`), and `Town` tells the shaders which one to show. The player and zombies take their height from `Town.height_at()` each step, not from gravity or by standing on colliders. From outside, a building shows every floor in `floors_seen()`: `shell_on()` gives the outer walls of each, which upstairs follow `HousePlan.upper_outline` (the real outline without its wings), so they stand exactly on the ones below; and `building_walls.gdshader` fades the floors above the player's away on the way in. An upper floor's collider is on layer 4 only, so it blocks zombies' sight and nothing else.
- **Zombies in closed buildings:** seen from above, nothing covers them, so anything that must not be seen in a closed building has to ask `Town.shows()`, from the frame it appears. `Town` does this for zombies, ragdolls and corpses. In first person the walls hide them.
- **Roofs:** `WorldMap.tops_of()` says which parts of a building are open at the top, and `RoofMaker` covers each. They are only drawn, with no colliders. A roof counts as one floor above what it covers (`UV.x`), so `roof.gdshader` fades it with the floors above the player. `Town.sight_angle()` knows how far eaves stick out. Slopes are flatter than the camera looks, so they hide nothing the eaves do not.
- **Placing made-up things:** meters and chunks are counted from the starting place, so a seed or a rule that uses them gives another result when a run starts elsewhere. Find candidates for a whole tile in `add_tile()` with `PlaceSeed`, then check for room when a chunk asks, once the tiles around are in. `test_same_from_any_start` compares runs from three addresses.
- **Any order:** phones in one game can read tiles in a different order, and must still build the same world. Never let the tile read first win. When two tiles disagree, pick by something both phones know, as `_gives_way()` does, and compare in `test_same_in_any_order`. A building's id is not the same on another phone; to name one, use the map tile and its outline.
- **Sidewalks:** made-up ones are roads like mapped ones, marked by `made`. `on_sidewalk()` covers both. They need crosswalks, so there are none without Overture data, and they end at the edge of a tile. `roads_in()` has their middle lines, for keeping off them; what is drawn is in `slabs_in()`. Mapped ones beside a street lie on the line a made-up one would have, not where the map has them.
- **Crosswalks:** near a junction, `StreetObjects` puts each in line with the sidewalk of the road it runs beside, using `SidewalkMaker.INSET`. Where a sidewalk crosses a lane, `SidewalkMaker` moves the crosswalk onto it.
- **Driveways:** made-up ones are in `roads_in()` too, with `made` set to `"driveway"`, so trees and plants keep off them. They are not streets: `on_street()`, front doors and the starting spot ignore them. Chunks draw them from `driveways_in()`, below roads and sidewalks. Each ends at a garage door. They are placed after sidewalks and street objects and make way for those, so anything new that is placed before them needs a check in `_is_clear()`. A home may have several: flats with a few garages at the alley have one to each.
- **Garages:** `WorldMap.garages` holds them by building: the house for one that is a room (`attached`), or else the garage itself, which is always a building of the map. `WorldMap.outbuildings` holds every small building that belongs to a home, garage or shed, and `is_house()` is false for those. All is decided when the tile is read, before any house is planned. An attached one gets corners of its own in the house's outline, so it has whole walls to itself, and `HousePlan` divides only the rest of the house. Its door is an ordinary entry of `walls_of()` with `garage` set, and `closed` when it is shut; anything that treats doors as ways in has to look at `closed`. Its cars are in `cars_in()` like those on the street.
- **Backyards:** `WorldMap.backyards` holds them by house, and `backyards_in()` by chunk. They are made after driveways and garages, and use `DrivewayMaker`'s lists of what is where, so those have first pick of a lot. None comes near the edge of a map tile, so no two tiles can disagree about one. The parts go where such things already are, so that trees, zombies and bullets need no new rules: fences and porch railings in `fences_of()`, pools in `water_in()`, tables and garden beds in `objects_in()`. Only patios and porches are new to the rest, and `_near_yard_floor()` keeps plants, trees and benches off them. The back door is in `walls_of()`, which every house plan starts from.
- **Pools:** the ground has no holes, so the water is flat and `pool.gdshader` paints the walls and floor that would be seen through it.
- **Trees:** `WorldMap.trees_in()` decides where they stand, as many as the real tree cover at each spot gives (`tree_chance()`), whether or not the map has a wood or lawn there. Without that data a usual number grows, by kind of ground, and `TreeKit` decides what they look like. Their meshes are grown ahead in idle frames, a few milliseconds a frame (`prepare_tree_meshes()`). Leaves are flat cards that cast no shadow. Simple shapes that are never seen cast it for them (`Foliage.clump_shade()`), so a change to how leaves are placed must move those too.
- **Low plants:** tufts, flowers and bushes are only meshes, so nothing has to make room for them; they keep off everything else. They are grown ahead, a few milliseconds a frame (`prepare_plants()`), and forgotten once their chunk is built. Bushes thin out over the player like tree crowns, with `clear_view.gdshaderinc`.
- **Ground tiles:** `grass.png` holds several tiles (`Town.GRASS_TILES`), and `ground.gdshader` picks one for each place, the first ones most often. Tiles are counted from the corner of a map tile (`_anchor_ground()`), so patches of earth or clover stay put when a run starts elsewhere nearby.
- **Benches and trash cans:** made-up ones are in `objects_in()` with the mapped objects, once the tiles around are in. Whatever is placed before them, as driveways are, must use `mapped_objects_near()` instead, or it would depend on which tile was read first.
- **Power poles and cables:** poles are made after driveways and backyards and before benches, and are in `objects_in()` with the other street objects, marked `made`. They go only by what their own tile holds, so driveways of the next tile must ignore them. A cable from one tile to the next is tied in `cables_in()`, once both are read: a street leaves an open end on each side (`PowerLines.open_ends`), and the ends that meet at the edge belong together. The real poles of a place are the fields `poles` and `transformers` in `backend/buildings.json`; a street that has some gets made-up ones only farther along. Give them right at the kerb of the street as the game draws it, or it does not take them for its own. Where cables hang is `PowerLines.HOOKS`, which has to match the model. Cables are only drawn: nothing touches them, and they cast no shadow.
- **Cars:** `Cars.places()` collects a tile's candidates when it is read, and `WorldMap.cars_in(chunk)` keeps those with room once the tiles around are in. A car lies wholly on its street, so nothing beside the road has to make room for it.
- **No network:** the game falls back to a small walled yard with one house, from `offline_house.txt`. Most tests run there.

### The camera from above: `camera_rig.gd`

Players never get it any more: for them the same rig sits at their eyes, see below.

It follows the player and looks north. Each frame it asks `Town.sight_angle()` how steeply it must look down to see the player over the walls to the south, and eases there, between `USUAL_TILT` and `MOST_TILT` (`LOW_WALL_TILT` for a wall one floor high). Only walls within 45 degrees of running across the screen count. Doorways are gaps, although the piece above a door covers the player for a step. The one exception is a building of more than one floor seen from outside: beside a wall that runs up and down the screen, the camera tilts just enough to show head and shoulders, if they would be hidden. Other things do not count: tree crowns, cars and street objects thin out in their shaders.

So the camera's angle can change at any moment. Work from the camera as it is, as `Player._under_screen()` does, and never assume an angle.

### First person: `first_person.gd`

`FirstPerson` decides when the game is seen through the player's eyes, and sets `first_person` on everything that then works differently: `CameraRig`, `Player`, `PlayerModel`, `Town` and `TouchControls`. It also brings the sky and the haze, which hides where the map ends. The player sets how far that is, from 30 m to 1 km (`FirstPerson.fog_distance`, the view distance in the settings). Past the chunks around the player it is the far view that is seen (see The map), and the fog waits until that is made. Zombies only come with a chunk, and the game server shows players none past 60 m, so they appear in plain sight there. This is how the game is played. The view from above is still in the code, behind `FirstPerson.wanted`, until Mark says it can go, and most tests turn it on. Much was made for that view, so look at what you change from eye level:

- **Buildings** stay whole: only the furniture still follows the building the player is in. Each chunk has ceilings, which are hidden from above. A shader that fades something with `active_building`, or thins it out over the player, needs a way to stop (`Town.first_person`).
- **Hiding zombies** is up to the walls, so `Town.shows()` is always true. A zombie is met only once nothing is between it and the camera.
- **The way the player looks** is `Player.look`, not the camera or the mouse. Thumbs and the mouse both change it through `turn_head()`. Shots start at the eyes instead of the chest; the game server knows how high those are, but not where the player looks.
- **The arms** are those of the usual model. `PlayerJoints` turns the upper body around the camera, so that the arms look the same up, level and down, keeps the head behind the eyes, and `PlayerModel.RAISED` lifts the arms into view for each way of holding something. It tucks the shoulders behind the camera and solves each elbow from there to the heel of the palm. The shoulder rolls back to make room for the elbow when the grip comes close to the eye. Hands farther than an arm's length pull the shoulder along, and into view if they go too far, so keep them near. The arms go with `Player.look` of the frame being drawn, because the chest turns later than the view: they trail it by about a degree at most (`TRAILING`). While a gun is held, the left hand is locked to its place on it (`on_gun`, read from the start of the reload clips), as blending clips would let it slide. The bones have all this only while `PlayerJoints.modification_processed` runs; read at any other time, they are as in the clips. During a swing the hand follows a path of `EyeSwing`, which has one for each kind of weapon, and not the clip, which is for friends who see it from outside.
- **Aiming down the sights:** `Player.sights` is how far the gun is up, and decides how fast the player walks. All the way up, no shot strays, but the gun sways: `Player.sway` turns both the gun and the shots away from the middle of the screen, and `max_sway()` is how far it can. `Sights` says where the sights of each model are. `PlayerJoints` holds the gun so that the line over them is where shots go, and brings the left hand along. A new gun needs a line in `Sights.PLACES`, from the numbers it is built with in `held_models.gd`, or it stays at the hip while the view zooms. Friends only see the gun raised, and watching one through their eyes does not show their sights.
- **In a car** the camera is at the driver's eyes in `Cockpit`, the inside of the car, which only the car seen from within has. `car.gdshader` leaves out the glass then, which it knows by its colors in `make_cars.gd`. The hands on the wheel are `SeatedArms`, a copy of the driver's body and clothes, as the real one is hidden and made for standing. `Player.look` is from straight ahead there, and eases back to it when nobody looks around.
- **Watching a friend** goes through their eyes (`OtherPlayer.first_person`). How far up they look is not sent, so the view stays level.
- **The mouse** is caught by a click, as browsers demand, and let go by Escape or a menu. Chrome keeps that Escape to itself, so the game never sees the key. `FirstPerson.mouse_lost` tells that the mouse is gone, and that opens the small menu.

### Time of day: `day_clock.gd` and `daylight.gd`

`DayClock` says what hour it is, from the game's seed and how long ago the backend made the game (`age`), so everyone in it has the same time. It counts real time, also while the game is paused. It knows nothing of the screen; `Daylight` shows it. The admin menu changes the time for everyone: the server has a clock too, and tells the others (`TIME`) and whoever joins later.

- **What `Daylight` sets:** the one `Sun`, which is the moon by night, the light of the sky, the color of the haze, the sky itself (`sky.gdshader`) and the orange filter under the Hud. Where the haze begins and ends is up to `FirstPerson`.
- **Things that glow:** a shader with `EMISSION` of its own that is not a lamp or a flash must multiply it by `own_light`, a value `Daylight` sets for all shaders, or it shines at night.
- **Shadows on the ground:** the meshes of roads, sidewalks and driveways face down. A new shader for such a mesh must use `sunlit.gdshaderinc`, or no shadow falls on it and it does not follow the light of the day.

### Player and guns

The categories planned for weapons, and what the game lacks for them, are in [weapons.md](weapons.md).

`player.gd` moves, aims, shoots and reloads. A gun is a `Gun` resource in `frontend/guns/`; add one by adding a `.tres` file and an entry with the same `id` in `backend/guns.json`. A shot is an instant ray, turned a little at random (`Gun.stray()`), and then every zombie is told about the noise.

**Accuracy and recoil:** `Player.max_stray()` is how far a shot can go astray right now. It takes in the gun, `unsteady` (how much walking spoils the aim), lost arms and the sights. Both the shot and the crosshair (`FirstPerson.crosshair_radius()`) go by it, so anything new that changes accuracy belongs in there. Recoil turns `Player.look` itself, in `_update_recoil()`, so the camera, the arms and the next shot all follow. It runs before the others in the frame, or the sights would shake. The view from above has no recoil.

**Headshots:** the shared collision shape says whether a zombie is hit, and `Zombie.head_hit()` whether that was in the head, a ball around the head bone where the animation has it right now. In first person that is where the ray goes. From above the ray is level, so `Player._strays_up_to()` works out how high the bullet really is. In a shared game the phone says that it was the head, and `ServerCombat` checks that the height can be right, because bodies are not animated on the server.

`ServedStats` asks the backend for the stats of guns, melee weapons, gear and zombies at the start of each run, while the map loads. `Player.refresh_gun()` and `Zombie.refresh_type()` take them over. They can have been changed on the [admin site](../backend/README.md#admin-site), so the numbers in the files are only what they start out with. They can arrive after the run has started, so read `player.gun` when you need it and keep no copies. Without a backend the numbers in the `.tres` file count.

**Health, energy, thirst and hunger** (`Condition.VITALS`) and their rules are in `Condition`, which the game server runs too. Health is in `BodyHealth`, by part of the body: `Player.take_damage()` picks a part by chance, `Player.health` is the sum, and setting it shares it out. `BodyHealth` knows nothing of the screen, so that it can move to a server. `keeps()` says how much of an ability is left without arms or legs; speed, swings, blows and shots are multiplied by it. At death every part is set to 0, so `health <= 0` always means dead. `PlayerRecord` sends them to the backend every five seconds and at death, and on a page load it gives back what was saved before the run starts. If the backend never answered, that run is not saved, so as not to replace values it still has. The game never waits on the backend for them during a run. The maximums and how fast thirst and hunger go come from `backend/vitals.json`. `VitalBars` draws them.

What is seen of a shot is only for show: `MuzzleFlash` on the gun and a `BulletTrail` flying to where the ray hit. Both are sized by the gun's `power`, read at each shot. The hit has already counted when the trail sets off.

**Melee:** a `MeleeWeapon` in hand turns the same press into a swing. `player.gd` runs it through winding up, striking and recovering (`Swing`); partway into the strike, `strike()` hits the zombies in front all at once and everything about the swing pauses for a moment. How long each part takes, the reach, the energy and what it does to a zombie are all worked out in `melee_weapon.gd` from its power, length, weight, speed and damage type. A hit that does not kill calls `Zombie.stagger()`, which overrides whatever state the zombie is in until it ends. A hit is also heard, like a shot, within the weapon's `hearing_range`. `SwingTrail` draws the streak, only for show.

`touch_controls.gd` sets `touch_mode`, the stick and the fire button on the player. A finger on the right looks around (`FirstPerson.look_speed` is the slider in the settings) and a button fires. The sprint and reload buttons are each a `TouchButton`, as are those for the sights, jumping and crouching, which only first person has; extend it for another round button. In touch mode the "shoot" action is ignored, because Godot also turns taps into clicks.

Anything that can be carried is an `Item`: a `.tres` file in one of `Item.FOLDERS`. `Gun` and `MeleeWeapon` extend it. The player carries copies, kept in `Player.belongings` (`Belongings`), which has all the rules about what may go where. It has nine slots (`Player.items`): two for weapons and two hands, which are the hotbar, and one for each kind of `Gear`. Worn gear has `pockets`, grids of cells that do not connect, and each piece keeps its own `contents`, also when taken off. Things take several cells (`Item.bag_size()`, for guns by type in `Gun.BAG_SIZES`) and can be `turned`. `Hotbar` picks which slot is in hand (`Player.hold()`), and `Inventory` only draws, follows fingers and asks `Belongings`. `Player.held` is that item or null, while `Player.gun` stays the last gun held, so check `holding_gun` before firing. Each carried gun keeps its own `ammo`. The admin menu lists every item by looking in the folders, and `Hotbar.give()` hands it over. A new run, or going to another place, starts with `Player.gun`, `Player.melee` and `Player.OUTFIT`, with a field dressing stowed in the jeans. `Belongings.new_item()` makes every copy, and gives gear its color (`Gear.dye_it()`, kept in `Item.tint`). `Belongings.outfit()` lists what is worn with its color, for the player's model, and `Belongings.protection()` is what `Player.take_damage()` takes off.

**Supplies** are `Consumable` items in `items/`. Each has its own pixel-art icon, cell size, restored vital and amount. Water restores hydration, beans and chips restore food, and bandages, bandaids and the existing field dressing restore only the chosen body part. In the combined inventory, tap a supply then its highlighted bar, or drag it there. A wrong target or a full bar does not spend the item; a used supply disappears and its effect stops at the vital's maximum. `Belongings.treat()` and `consume()` run the same checks on phone and server. The server sends its values after use, including after refusal, and its carried items again on refusal. For now the five new supplies come from Admin > Items > Other, not the world. Place one in hand slot 3 or 4, select it and press the attack/use control once: the bottle is opened and drunk, beans and chips are opened and eaten, and medical supplies are applied. The hotbar shows progress. Healing automatically chooses the part missing the most HP; the inventory still allows an explicit target. Walking is slowed during use; switching slots, a menu, a hit or entering a vehicle cancels. At completion the server independently checks the held item, target and elapsed time before spending it. Wire.Pose carries a normalized use phase for other clients.

### Zombies: `zombie.gd`

The animations every type needs, and how to add a type, are in [zombies.md](zombies.md).

```mermaid
stateDiagram-v2
  IDLE --> CHASING: sees the player, or is shot
  IDLE --> INVESTIGATING: hears a gunshot or a blow
  INVESTIGATING --> CHASING: sees the player, or is shot
  INVESTIGATING --> IDLE: finds nobody
  RISING --> CHASING: is on its feet
```

- A type's stats are a `ZombieType` in `zombies/types/`, with a copy in `backend/zombies.json`. `zombie.type` holds them for one zombie, with the backend's numbers; `Zombie.type_of()` gives them for a kind.
- Seeing takes distance (`notice_range`), being ahead of it (`view_angle`) and a clear line past walls and trees. Within `TOUCH_RANGE` it notices someone behind it too. Hearing takes only distance.
- These distances go with the size and speed of people, not with `WorldMap.SCALE`.
- A new zombie faces a random way, so a test that needs one to see the player must turn it to them.
- They move along `Town.find_path()`, worked out about four times a second. Without a path they head straight for the target.
- Paths are points seen from above, even up stairs. Each floor number has its own navigation map, and `find_path()` joins them at the stairs.
- `kind` (man, woman, a fat or muscular one of either, or a crawler), `walk` and `run_luck` are drawn from the chunk's seed when `Horde` spawns them. `ZombieModel.become()` then puts on the body, so `zombie.tscn` has no model of its own.
- `Horde` picks an outfit from the generator state without drawing another random number. The server includes it when introducing a zombie. A corpse passes its outfit to the zombie that gets up.
- The Zombies tab in the in-game Admin menu previews the current models in an isolated viewport. Change type, outfit, hair colour or damage without changing the horde. On the web admin site, Next look cycles through five examples per card.
- `tools/zombie_paint.gd` paints five tops, five bottoms and five pairs of shoes per body. Each patch of clothing has its alternatives beside it in the texture. `wardrobe.gdshader` uses the offsets in UV2 to pick each independently. The fourth choice selects a hairstyle from `zombies/hairstyles.res`. The fifth sets a shared natural hair tint. A `BoneAttachment3D` carries that piece on the head, including during ragdoll motion. The sixth choice selects a damage pattern. Each build shares one texture across the base mesh and five damaged meshes baked by `tools/zombie_damage.gd`. Walkers can lose an arm and crawlers a leg. This is cosmetic and keeps the original skeleton, attacks and ragdoll physics. Regenerate with `tools/godot.sh --script res://tools/make_characters.gd -- --zombies-only`, import, then run `draw_zombies.gd` for the admin cards.
- Those whose `run_luck` is under their type's `run_chance` run while `CHASING`. Investigating ones always walk. For crawlers the two are running and galloping.
- **Attacks** run beside the states: a chasing zombie in reach goes through winding up, striking and recovering (`Attack`), and only checks where the player is when the strike lands (`_strike()`). Then it calls `take_damage()` and `stagger()` of its target, a `Survivor`: the `Player`, or a `StandIn` on the game server. `Zombie.stagger()` ends an attack, and `take_damage()` calls it when one is still on its way.
- The player's stagger is not a clip: `PlayerJoints.jolt` bends the upper body the way the hit pushed, so it works with anything in hand. In first person it bends far less, and the eyes go along (`CameraRig.EYES_THROWN`).
- `Player.stagger()` is called for every hit, and shows it even when it does not stagger: blood, and `was_hit` for the red edges of the screen (`HitFlash`). The server tells everyone (`STAGGERED`), so that others see it on `OtherPlayer`.
- `met` is set by `Town` once a zombie is on screen, and by `alert()`. The minimap and `ZombiePointer` leave out the others. `in_sight`, also from `Town`, says that no wall is in the way, and the minimap needs both (`Minimap.shows()`).
- `frozen` stops them while the ground under them is not built.
- They go after the nearest of `survivors`, and stay with that one until they are dead or gone.
- `Horde` spawns them, out of sight of every survivor, and removes those in chunks left behind, except chasing ones. It runs on the phone of someone alone, or else on the game server. When a chunk is built, its zombies and bodies are added one a frame.

### Corpses: `corpse.gd`

Dead zombies that were there before the player came. Those the player kills are ragdolls, below.

- `CorpsePlaces` picks where they lie in a chunk, from the run's seed, and `Horde` puts them there along with the chunk's zombies. With a game server, phones lay the same bodies but do not know which can get up.
- A `Corpse` is only a posed model, and is not in the "zombies" group. So the minimap, aim assist, swings and gunshots ignore it, and one that can get up looks no different from the rest.
- When one gets up, `Horde` swaps it for a zombie of the same kind in the state `RISING`, which starts in the very same pose. Its place goes in `risen`, so that it is not found lying there again.

### Dead zombies: `ragdoll.gd`

- `Zombie.take_damage()` hands the zombie's model to a new `Ragdoll`, which gives it jointed physics bodies, throws it, and deletes all the physics once it lies still. What is left is a posed model.
- The joints allow what a falling body should do, and are made to include the pose it died in (`_make_fit()`). One killed while getting up is folded much further, and joints that start past their limits throw the body away.
- A wall, a fence or a tight gap can hold a body up, a fat one can sit on its own belly, and one beside a car can end up bent over it on its feet. After a second, or once it comes to rest, a body whose back or legs still stand up (`is_upright()`) is pushed over (`_topple()`), each time harder and another way. From the third push on, it falls through whatever holds it (beside stairs there is no third push, as a body falling through a railing gets stuck in the edge of the floor), and from the fifth, outdoors, its arms and legs no longer prop it up. Whether it stands is measured from the floor alone: a head just above a car's hood is still high up.
- How hard it is thrown is the weapon's `power` (`knockback()` in `Gun` and `MeleeWeapon`), times the slider in the Admin menu (`Ragdoll.force_scale`), which is only for trying values out.
- The living walk without a floor, at `Town.height_at()`, so floors have no colliders a body could use. Each falling body brings its own: the ground, plus `HousePlan.solid_floors()` in a house.

### Blood: `blood.gd`

`Player` calls `shot()` or `struck()` when it hits and `wounded()` when it is hit, `Zombie` calls `death()`, and `Ragdoll` calls `pool()` once it lies still, all through `Blood.current`. It is only for show.

- Every piece is a flat square in one `MultiMesh`, written once when it appears. `blood.gdshader` moves it and draws its pixels: the splash at the wound, puffs and streaks of spray, and the spatter on the ground, which is one square for a whole hit.
- The transform of a piece is not a transform. It holds the speed, times and sizes; `_put()` is the only place that fills it.
- How much there is comes from `strength()`, from the weapon's `power`. `power_of()` works that out from a throwing speed, for deaths and pools.
- Its clock is its own, which is how `hold()` slows it for a melee hit.

### The model library: `library/`

`ModelLibrary` lists every decoration and world object, with its options (shape, parts) and which parts take a color. `pieces_of()` says which meshes make up one. It holds no models itself: they come from the files the game uses, or from the code that builds trees, bushes, fences and pools. The current map does not read it.

`tools/export_library.gd` writes all of it to `build/library/` in every build, and `backend/admin/model_viewer.js` draws it on the admin site. Versions made there are kept in the database and served at `/api/variations`: a model, a value for each option, colors and a size.

### Models and textures

**Pixels are one size on everything**, `PixelSize.PER_UNIT` (33 to a world unit), with the same number for shaders in `map/pixel_size.gdshaderinc`. `test_pixel_size` measures the pictures and models. Held melee weapons match the pixel density of their painted icons. Guns, hands and forearms use twice that density along each axis so the sights and fingers stay crisp at eye level. The icons still set the physical lengths. A model drawn larger than it is made needs `Sculptor.pixels_per_meter` set with `PixelSize.for_scale()`. A shader that lays a texture on the world reads it with `crisp()` and `read_crisp()` from that file, and its picture needs mipmaps in its `.import`; otherwise it sparkles as the camera moves.

Generated files; change the script, not the output:

| Script in `frontend/tools/` | Makes |
| --- | --- |
| `make_characters.gd`, with `model_sculptor.gd`, `held_models.gd` (weapons) and `hand_model.gd` | `player/player.glb`, `zombies/zombie.glb` (the man), `zombie_female.glb`, `zombie_fat.glb`, `zombie_fat_female.glb`, `zombie_muscular.glb`, `zombie_muscular_female.glb` and `zombie_crawler.glb` beside it, and their `.png`. Also the textures of what the player holds and wears, in `guns/models/`, `items/models/` and `player/clothes/` |
| `draw_zombies.gd` | `backend/admin/zombies/*.png`, five walking previews per type for the admin site |
| `make_street_objects.gd`, with `model_sculptor.gd` | `map/street/street_objects.glb` and its `.png`: one texture for every kind, so a chunk draws all its objects at once |
| `make_cars.gd`, with `model_sculptor.gd` | `map/street/cars.glb` and its `.png`. Bodywork is grey with half its alpha, which `car.gdshader` tints with each car's color. Also `clean_cars.glb` and its `.png`, for vehicles that work (`Vehicle`). Their wheels are separate nodes, and `car.gdshader`'s `paint` colors them |
| `make_furniture.gd`, with `model_sculptor.gd` | `map/houses/furniture.glb` and its `.png`. Cloth is painted pale and tinted in the game |
| `make_textures.gd` | `map/ground/*.png`, `map/trees/*.png`, `map/plants/plants.png`, `map/yards/yard.png`, `map/houses/rugs.png`, and `roof_tiles.png`, `floors.png` and `walls.png` in `map/houses/`, which hold numbers for `roof.gdshader`, `building_floor.gdshader` and `building_walls.gdshader` and not colors |
| `make_controls.gd` | `gear/*.png`, and `ui/*.png`: gear art, interaction buttons and legacy pixel icons |
| `make_interactions.gd` | `interactions/*.png`: the lock, its tools, the ignition and the car key |

Pixel art of guns is made from photos by [`tools/gun-art/`](../tools/gun-art/README.md), which is Python and not part of the game. Its `styles.py` holds the one look and the colors all guns share. All weapons are drawn at one scale from their real length, and the game reads that length back from the picture's width (`Item.real_length()`), so do not resize a finished picture. `held_models.gd` has the same colors for the models of the weapons.

`player_model.gd` and `zombie_model.gd` play the animations. Speed is matched to the feet by `WALK_LENGTH` and `RUN_LENGTH` for the player, and by `WALKS` and `RUN` for zombies. All zombies share the same bones and set of animations, which is what lets `ragdoll.gd` work on any. Fat and muscular ones have the shoulders and hips further apart.

- **The player** blends from the walk into the run between walking and sprinting speed, which `player.gd` hands to the model. On the run the gun is held at the chest and comes up to shoot. Its hands are kept steady against the bounce of the hips, and `player_joints.gd` adds a slow drift that does not follow the steps.
- **What is in hand** picks the arms. `PlayerModel.hold()` takes `Player.held` each physics step: a `Gun`, a `MeleeWeapon`, a `Consumable` with a registered model, or anything else, which counts as empty hands. `SupplyModels` builds textured props under the hand attachment and `SupplyMotion` defines camera-relative wrist paths driven by `SupplyUse`. In third person the same gesture uses the actual shoulders. A `Gun` of type "rifle" is held at the shoulder, with clips of the upper body alone (`rifle_*`), one for each way of moving. The last two are clips of the arms alone (`arms_melee_*`, `arms_empty_*`), laid over the same legs. A swing (`melee_swing`) is laid over the chest and arms of whatever else plays; `PlayerModel.swing_at()` says how far it is, so its pace follows the weapon. A reload works the same way (below). Each weapon has a mesh of its own, found by its `id` in `PlayerModel.WEAPONS`; one that is not listed shows a stand-in of its kind (`STAND_INS`). For a new weapon, draw it in `held_models.gd` from measurements of its photo, add it to `_player()` in `make_characters.gd` and to `WEAPONS`, and give it a material in `guns/models/` or `items/models/` and in `player.glb.import`. A new way of holding needs a kind in `kind_of()` and `hold_kind()`, poses in `HandPoses`, and that kind in `OtherPlayer.clean_look()`, or other players see empty hands. Meshes are made `HELD_SCALE` times larger than life; if that changes, so does `Gun.MUZZLE_REACHES`.
- **Hands** have a palm bone and three joints in each finger, drawn by `hand_model.gd`. The `hand_R` bone anchors the gun. `HandPoses` offsets the palm from that anchor and curls each finger. The forearm and palm share a strip of skin across the wrist. `PlayerModel._show_fingers()` opens the support hand before it takes the magazine and again before it reaches for the slide. Where a weapon sits in the hand is `PISTOL_AT` and `RIFLE_AT` in `held_models.gd` and `PlayerModel.FIST`; change those and the poses together, and look at them in first person.
- **Weight in first person** comes from two kinds of motion. The clips in `make_characters.gd` let the grip rise just after a footfall. `PlayerModel._carry()` adds a little lag as the player changes speed, which fades as the sights come up. That is measured from the view, so looking around on the move does not throw the gun aside. A shot pushes both hands back together, lifts the muzzle and lets it settle. The stock steadies the rifle. These movements leave the camera and shot direction alone. `test_first_person_grip` checks the wrist angles and return to aim on each gun, and `test_first_person_holds_steady` how far the hands move.
- **Reloads** use one `reload_<weapon id>` clip per gun. `make_characters.gd` bakes the hand positions and the travel of the `slide` bone from `RELOADS`. The rifle uses that bone for its bolt handle. The wrist and muzzle follow separate curves in `_grip_arc` and `_grip_turn`. Their keys share velocity through each pose, so the held gun can keep moving while the support hand changes direction. Keep the draw towards the camera shallow and avoid adding a second lift in first person. The importer samples the one-second clip at 30 Hz, so give the slide at least one full sample at the rear stop before it springs forward. Rebuild the player model after changing the profiles or the handoff times in `PlayerJoints`. The clips start at a standstill. During the reload, `PlayerJoints` removes most of the bob and turn of the hips in first person (`RELOAD_BOB`).
- **Reload timing** comes from the gun’s `reload_time`. Keep the defaults in `backend/guns.json` and the matching `.tres` files together. The admin site can override the duration. `PlayerModel.reload_at()` and `Wire.Pose.reload` use a fraction from 0 to 1 so the clip, fingers and magazine follow the same timing on every client. `PlayerJoints` passes the magazine between hands while they meet. `test_first_person_reload` checks the order and the return to rest on all four guns.
- **Bodies and clothes:** `player.glb` holds two bodies in underwear, `Body` (the man) and `Woman`, and a mesh for each garment, all on the same bones, so every garment fits both. `PlayerModel.wear()` takes `Belongings.outfit()` each physics step and shows what is worn, tinted; `LOOKS` lists the garments for each slot by the `id` of their gear. For a new garment, draw it in `make_characters.gd`, a little further out than the layer below and with its rings at the same heights, or skin pokes through when it bends. Paint it `PALE` if it is to take a tint. Then add its material to `player/clothes/` and `player.glb.import`, and its name to `LOOKS`. Boots show with any pants, since there is no slot for shoes. Only the body shows through walls: clothes set the stencil (`stencil_mode = 3`) without a silhouette of their own, or the layers would add up to a patchy one.
- **Man or woman** is picked in the admin menu for now and kept in the browser's settings (`PlayerModel.body`).
- **Jumping and crouching:** `Player.lift` is how high the feet are and `Player.lowered` how far down the body is, from 0 to 1. Landing bends the knees with the same value. `PlayerModel.stand_at()` takes both, `Wire.Pose` sends them, and `Player.eyes_over()` gives the height of the eyes, where shots start. `global_position` stays on the ground. The clips (`crouch_idle`, `crouch_walk_*`, `jump`) move only the legs and hips, under whatever the arms do. The hips go down by `PlayerJoints.CROUCH`, and so do the eyes, which keeps the arms still on the screen. After changing it, make the model again. In first person the arms are also thrown about a little by a jump (`JUMP_THROW`).
- **Turning:** the player node faces the aim at once, and shots and aim assist use that. `PlayerModel` is top level, so it does not turn with it; it follows the player's place each physics step and eases the hips and chest round. Use `PlayerModel.facing()` for where the body looks to point, as friends' arrows on the minimap do, and the player's own direction for where shots go.
- **Legs:** on the move, the hips turning swings the legs through the eight walking or running clips. Standing, `player_joints.gd` keeps the feet planted and steps them round, and it twists the chest to the aim. It works on top of the clips, so `get_bone_global_pose()` does not show what it did.
- **The player's death** is an animation, not a ragdoll. `Player._way_to_fall()` turns the body to where it fits between walls and gives the slope of the stairs it lies on. The restart screen waits for `PlayerModel.DYING_TIME`; the R key does not.

### Screen

`ui/hud.tscn` holds the gun panel, the player's bars, hotbar, inventory, touch stick and messages. The hotbar and inventory draw their slots with `ItemSlot`. The inventory follows fingers itself, because Godot turns only the first one into clicks and the other thumb is often on the stick. The minimap and settings are added by `main.gd`. `SettingsMenu` is the gear, the small `EscapeMenu` that it or Escape opens, and the settings sidebar behind that. It also holds the second sidebar, `AdminMenu`; both are a `Sidebar`. `is_open()` is true for any of them. A new admin tool goes in one of the categories there, or in a new one from `_add_category()`. The minimap turns with the camera, not with the player's body, so that it is also right in a car and while watching a friend. `MapChunk` makes its flat meshes, with colors whose alpha says what each thing is (road, roof, water); `ui/minimap.gdshader` reads that to pick a texture. The minimap draws its own ring and north marker. Its cross, arrow for friends and zombie marks come from `tools/make_controls.gd`. `FullMap` is the map that a tap on the minimap or M opens. It handles fingers itself, as the inventory does, and draws with the same shader. Tiles that the game has read come from its `WorldMap`; the others are downloaded with `MapLoader.outlines()` and read into a `WorldMap` with `only_outlines`, which is let go of once the tile is drawn. So looking at far places never changes the game's own world. Add anything new that can be tapped to `touch.blockers`, or a thumb on it also moves or fires. (The gun panel has its own check in `touch_controls.gd`.)

**The font** is set once for everything, in `project.godot` (`gui/theme/custom_font`), so new text needs nothing. The admin site has a copy of its own, and `AdminMenu` hands the font to the page for the address box.

**Text sizes** are in `TextSizes`, one set for phones and one for computers. `TouchControls` switches between them when the first finger or key shows which it is, and all text changes at once. So never set a font size on a control. Leave it alone for the usual size, or set `theme_type_variation` to one of the names in `TextSizes`. Code that draws text itself asks `TextSizes.of()` each time it draws. Check new text at both sizes: it has to fit on a phone. The admin site has its two sizes at the top of `admin.css`.

### Interactions: `interactions/`

`InteractionMenu` is a panel over the game that shows one `Interaction`, such as `LockPicking` or `CarKey`. Open one with `main.interactions.open(interaction, subject, by_touch)`. When it ends, `finished` tells once what it was about and whether it was solved. What follows is up to the caller, so that a server can decide it later. `Vehicles` and the admin menu open them.

- **It does not pause**, because a shared game cannot. `Player.busy` keeps the player still, and the panel takes all input.
- **Anything random comes from a seed** given to the interaction. `LockPuzzle` holds the rules of a lock without screen or controls, so a server can run it.
- **Drawing** is 320 by 190 pixels in a viewport of its own, shown twice as large, so that things that turn stay on the same pixels.
- **A new one** extends `Interaction`, gets a button in `AdminMenu._add_interactions()`, and has to work with thumbs, with a mouse, and with keys.

### Working cars: `vehicles/`

`Vehicles` holds the cars that work, finds the one the player is beside, and tells `ActionButtons` what can be done: pick the lock, get in, start, get out. It also turns the controls into pedals and steering (`CarDrive.by_stick()` for a thumb; `toward()` is for the view from above), and points the camera from above. A `Vehicle` is one car: it moves, stops at walls and finds the zombies it runs into. `VehicleState` holds what it allows and `CarDrive` how it speeds up and turns, both without a world, screen or controls.

- **With a game server,** `ServerVehicles` has the cars. The phone asks for everything with `GameLink.ask_car()`, and the server tells everyone how a car is now with one message, `CAR`. Only the driver's phone moves a car. It sends where its driver sits, as the player's own place with `Pose.SEATED`, and the server and the other phones work out the car from that. Without a server, `Vehicles` does it all.
- **Being seated** is one value, `Player.seated`, and `Player.driving` says that the engine runs too. Ask `Player.is_occupied()` before letting the player do anything with their hands or feet.
- **Running over** a zombie follows the rule for shots: the driver's phone says who was hit, and the server checks it. A zombie that is sure to die falls on that phone at once.
- **A car that stands** goes through `Town.park()`, which keeps it in `WorldMap.parked` for the run and bakes the navmeshes around it again, so that zombies walk round it. `Town.unpark()` undoes that when it is started. Each takes some milliseconds, so never call them while it drives.
- **A new kind of car** needs a clean model, an entry in `Vehicle.KINDS`, `Cockpit.CABINS`, `CarDrive.KINDS` and `Cars.SOLIDS`.
- **Something else to do with a thing close by** gets an entry in `ActionButtons.ACTIONS`.

## Backend

Plain Node with no packages. Routes are listed in [`backend/README.md`](../backend/README.md).

- `server.js`: the routes, tiles, address lookups, and marked entrances and trees.
- `guns.json`, `melee.json` and `gear.json`: the stats of every weapon and piece of gear. `guns.js`, `melee.js` and `gear.js` check them, and a mistake stops the backend from starting, so the build fails.
- `vitals.json`: the maximums and rates of health, energy, thirst and hunger, and each body part's health and chance to be hit, checked by `vitals.js`. A player's own values are in SQLite, by an id their browser made up.
- `overture.js`: runs DuckDB to cut an area out of Overture. The first visit to a new area starts this in the background, and the game goes without until it is done.
- A kind of row added later has a name in `overture_extras`. On start, the server adds it to stored areas that lack it, in the background, and leaves their other rows alone.
- `buildings.js`: what was picked for single buildings, by tile. Only changes are stored, under a point inside the building, as OpenStreetMap's tiles have no lasting ids. `Games` sends it as two parts: `building_shapes`, fixed for a game, and `building_details`, which is `live`. After a change of shape, the next game at the place gets a fresh map (`hasChanged`).
- `keys.js`: which devices may change buildings. The admin site makes a link with a key, and `AdminKey` keeps it in the browser.
- `elevation.js`: the heights of the land for a tile, from the USGS's 3DEP service. Only the United States has them. It also tells a new game how high its starting place is (`ground`).
- `canopy.js`: works out how much of the ground is under trees from a worldwide map of tree heights. Where that has nothing, the game grows a usual number of trees.
- `store.js`: the only file that touches the database.

An answer of `available: false` means "not known yet", not "nothing there".

## Physics layers

| Layer | Bit | On it | Stops |
| --- | --- | --- | --- |
| 1 world | 1 | Walls, tree trunks, crates, cars | People and bullets |
| 2 player | 2 | The player | Zombies |
| 3 zombies | 4 | Zombies | People and bullets |
| 4 house walls | 8 | Walls and trunks, as well as layer 1, and the ground of a world with hills | Zombies' sight |
| 5 water and fences | 16 | Water, fences, stair railings, street objects and furniture | People, not bullets |
| 6 ragdoll floor | 32 | The ground and floors under a falling body | Only falling bodies |
| 8 land | 128 | The ground of a world with hills (`MapChunk.LAND_LAYER`) | Bullets and blows, not people |

## If you change this, check that

| Change | Also check |
| --- | --- |
| How zombies move or their states | `empty()` in `horde.gd`, `Act` and `ZombiePuppet` for how phones show it, `RISING` in `zombie.gd`, which nothing may interrupt but death, zombie colours in `minimap.gd`, `WALKS` in `zombie_model.gd` (stride), `Town.find_path()`, and `test_zombies_idle_until_close`, `test_hearing`, `test_zombies_fill_the_map`, `test_served_zombies`, `test_stairs` |
| Something solid on the map | Three places: its collider, its hole in the navmesh (`_add_navigation`), and `WorldMap.is_open()`, so nothing spawns in it. Usually `_add_minimap` and `_room_for_tree()` too |
| The size of the player or zombies | Both scenes and `ZombieModel.SCALE`. What people need: `MapChunk.AGENT_RADIUS`, `Furniture.WALKER`, `DOOR_WIDTH`. What follows from a body: `MUZZLE_HEIGHT`, `MUZZLE_REACH`, `BODY_AHEAD` and `BODY_BEHIND` in `player.gd`, `WALK_LENGTH`, `RUN_LENGTH`, `ARM_REACH`, `Zombie.RADIUS`, `EYES`, `attack_range` (here and in `backend/zombies.json`), `HEIGHTS` in `zombie_model.gd`, and the room dead bodies take in `corpse.gd` and `corpse_places.gd` |
| How houses are laid out | [houses.md](houses.md), `test_house_plans` and `test_other_buildings`. `tools/draw_houses.gd` draws plans of real buildings, with their furniture, to look at |
| A model of a decoration or world object, new or renamed | `ModelLibrary`, or it is missing on the admin site (`test_model_library`). An option's values are kept with saved versions, so do not rename those |
| How a shader colors furniture, street objects, cars, trees or plants | The copy in `backend/admin/model_viewer.js` |
| A piece of furniture | Its mesh in `make_furniture.gd`, the rooms it may stand in and its size in `furniture_rules.gd`, its arrangement in `furniture.gd`, its place in `ModelLibrary`, and `test_furniture`. A drawer or door is a mesh of its own, with a line in `FurnitureRules.OPENS` |
| Anything placed or measured by height | The player and zombies can be upstairs, so compare heights as well as places on the map. On hills nothing is at 0: a floor is `floor_of()` above it, and a spot outdoors `Terrain.at()` (`test_hills`, `test_hill_town`) |
| Something new on the map | It needs its height. Flat on the ground: make it flat and `drape()` it. Standing: lift it to `Terrain.under()`. Part of a building: add it to the builders that `MapChunk._stand_on()` raises, and its colliders to the building's body. A shader that reads `VERTEX.y` of a building must take `CUSTOM0.x` off. If it is seen from afar, `FarCell` needs the same (`test_far_hills`) |
| Walls or doors | `wall_pieces()` feeds the mesh, colliders and navmesh. The drawn pieces must share their corner points exactly, or slots and specks show between them (`test_doorway_walls`). Also `Town.sight_angle()`, `building_walls.gdshader`, `offline_house.txt`, and the door marks in `_add_minimap` (`test_minimap_doors`) |
| How a wall, roof, road, sidewalk, driveway, water or land is colored: its shader, its picture or its tint in `Town` | `FarLook` has the same rule for the far view, or a house changes color as its chunk is built. `tools/check_far_colors.gd` draws each both ways and says which are off. It draws, so it needs a screen. From `frontend/`: `xvfb-run -a godot --rendering-method gl_compatibility --script res://tools/check_far_colors.gd` |
| What a building looks like from outside: its walls, how high they are, its roof, which buildings have windows | `FarCell._add_building()` draws the same from afar, and `test_far_view` compares the two. It draws it twice: as a shape (`far.gdshader`) and as cards (`_add_building_cards()`, `far_cards.gdshader`). What walls and roofs share is in `far_surface.gdshaderinc` |
| How the rooms of a house are planned, or which part of it has a floor above | `HousePlan.foresee()` has to tell the same before the rooms are drawn (`test_far_view`) |
| A kind of tree, or how leaves are colored | `tools/make_far_trees.gd` makes `map/far/far_trees.png` again, the pictures of trees from afar, which `far_cards.gdshader` draws. `FarCell.SPECIES` lists the kinds in the picture's order, and `FarCell._add_trees()` repeats the draws by which `TreeKit.build()` gives each tree a shade of its own |
| Something new that is seen from a hundred meters, such as a tower or a billboard | It pops up when its chunk is built, unless `FarCell` draws it too |
| How high walls or ceilings are | `MapChunk.WALL_HEIGHT` and `HousePlan.FLOOR_HEIGHT` go up together, with `RoofMaker.HIGHEST` and `floor_height` in `building_walls.gdshader`. The ground floor of one building can be higher: always ask `WorldMap.wall_height()`, or the `top` of the piece from `wall_pieces()` |
| Windows | `KINDS` in `windows.gd` against the pictures `make_textures.gd` draws, and `test_windows`. The camera looks down so steeply that anything sticking out of a wall above one, such as an eave, hides about twice its own depth |
| The shape, height or overhang of roofs | `Town.sight_angle()`, the camera's `near` (`RoofMaker.HIGHEST`), and `test_roofs`. A new kind of tile goes in `ROOF_TILES` in `make_textures.gd`, `RoofMaker.Cover` and `COLORS`, and `kinds` in `roof.gdshader` |
| The floors or stairs of a house, or a porch | `HousePlan.height_at()` and `Porch.height_at()` for the living and `solid_floors()` and `solid()` for dead bodies |
| Where streets, mapped sidewalks or crosswalks are drawn | `SidewalkMaker`, which lines up with all three, and `test_made_sidewalks`. `LaneLines` stops for junctions and crosswalks as `StreetObjects` finds them (`test_lane_lines`). `CurbMaker` follows the asphalt that `MeshBuilder.add_strip()` draws, and is lowered at paths and driveways (`test_curbs`) |
| Something flat on the ground, or something tall | Flat things lie millimetres apart, at the heights in `MapChunk._add_roads()` and `_add_street_objects()`, and `CurbMaker.LOWERED`; give each its own or they flicker. From afar they lie a centimeter apart, in the same order (`FarCell.LAND` to `ROAD`). On hills these are heights above the ground, which `drape()` adds. Indoors, from the bottom: a room's floor, rugs (`Furniture.RUG_HEIGHT`), then blood (`Blood.INDOORS`). The camera's `near` is 4 m to keep them apart, so nothing may come that close to it. That also limits how tall buildings can be: a fifth floor would reach it |
| A kind of street object | Its class in `overture.js`, its mesh in `make_street_objects.gd`, and `KINDS`, `SOLIDS`, `REACH`, `KERB_GAP`, `WALL_GAP` and `LOW` in `street_objects.gd` |
| A kind of car | Its mesh and the lid of its trunk in `make_cars.gd`, broken and clean, and `KINDS` and `SOLIDS` in `cars.gd` |
| A type of zombie, or an animation for them | [zombies.md](zombies.md) |
| A way for zombies to walk | A pose in `make_characters.gd` and its stride in `ZombieModel.WALKS`. `test_zombie_kinds` fails if the feet skate |
| The head of a zombie model | `HEAD_MIDDLE` and `HEAD_RADIUS` in `zombie_model.gd`, and `test_headshots` |
| Bones or the size of the zombie models | `PARTS` in `ragdoll.gd` |
| What can be picked for a building | A line in `FIELDS` in `backend/buildings.js` and in `BuildingDetails`, which must agree (`test_building_details`), and its words in `BuildingPage.refresh()`. If walls or the ground depend on it, set `shapes`, and read it from `WorldMap.look_of()`, which adds what `Decorations` gives a building, or `shape_of()` for only what was picked |
| Another way to design a place by hand, such as placed decorations | `all()` in `backend/buildings.js` and `admin/map.js`, or the admin site's map does not show it in red |
| What a tile's extras hold, or a new extra | Both ends: `extras` where `server.js` makes `Games`, `overture.js`, `canopy.js` or `elevation.js`, and `MapLoader` with `WorldMap.add_tile()` |
| A type of zombie's stats | `backend/zombies.json` and its `.tres` file must agree (`test_zombie_stats`). A new stat goes in `STATS` in `zombies.js`, `ZombieType` and `ZombieType.use_stats()` |
| A gun's stats | `backend/guns.json` and its `.tres` file must agree (`test_gun_stats`). A new stat goes in `STATS` in `guns.js`, `Gun` and `Gun.use_stats()` |
| A melee weapon's stats | `backend/melee.json` and its `.tres` file must agree (`test_melee_stats`). A new stat goes in `STATS` in `melee.js`, `MeleeWeapon` and `MeleeWeapon.use_stats()` |
| A piece of gear | `backend/gear.json` and its `.tres` file must agree (`test_gear_stats`). Its icon is made in `make_controls.gd`, pale if it is dyed. Its id must also be in `PlayerModel.LOOKS`. Its pockets must fit the screen (`ROOM_COLUMNS` in `inventory.gd`). A new stat goes in `STATS` in `gear.js`, `Gear` and `Gear.use_stats()` |
| How much bigger a model is drawn than it is made (`ZombieModel.SCALE` and `HEIGHTS`, `Furniture.SIZE`) | Its pixels grow with it. Make its texture again, and run `test_pixel_size` |
| The kinds of wall | `WallFinishes.Kind`, `OF` and `COLORS`, `_save_walls()` in `make_textures.gd`, `KINDS`, `VARIED` and `BRICK` in `building_walls.gdshader`, and `test_wall_finishes` |
| The kinds of floor | `RoomFloors.Kind` and `COLORS`, `_save_floors()` in `make_textures.gd`, `KINDS` and `VARIED` in `building_floor.gdshader`, and `test_floors` |
| The rows or columns of `plants.png`, or the number of grass tiles | `make_textures.gd` against `PlantBed.SHEET` and its rows, and `Town.GRASS_TILES` |
| Health, energy, thirst or hunger, or a new one | `backend/vitals.json` and the numbers in `condition.gd` and `body_health.gd` must agree (`test_vitals`). A new part of the body also goes in `PARTS` in both `vitals.js` and `BodyHealth`, in `BODY` in `make_controls.gd`, and in `inventory.gd`. A new one also goes in `IDS` in `vitals.js`, `Condition.VITALS` and `VitalBars.BARS`, with an icon in `make_controls.gd` |
| The map layers read | `WorldMap.LAYERS`; layers not listed are never decoded |
| Where the player is drawn, or the camera's angle or height | `out_of_view()` and `MIN_SPAWN_DISTANCE` in `horde.gd`, `zombie_pointer.gd` and `test_camera_tilt` |
| An effect that appears mid-game | Add it to `WarmUp` in `main.tscn`, or its first use stutters |
| Stored tables | The live database is not rebuilt by a new version. See [`deploy/README.md`](../deploy/README.md) |

## Tests

`frontend/tests/run_tests.gd` plays the real game without a screen. Map tests use one saved tile of Zelienople, Pennsylvania, so they need no network. Set `game.world` to test a map you make yourself. `backend/tests/` tests games: `node --test 'backend/tests/*.test.js'`. For the rest of the backend, the build only checks that it starts, keeps a player's values and serves a stat changed on the admin site.

## Known leftovers

- `zombie_pointer.gd` shows an arrow when three or fewer zombies exist. It was made for finishing a wave.
- `Player.heal()` is not used by anything yet.
- The far view is made only in frames that `Town` has to spare. Someone who drives fast can outrun it, and the fog then comes as near as `FirstPerson.FOG_SURE` until it has caught up. How often that happens on a phone is not measured.
- The sky is still one shader with clouds. Hills, woods or a skyline beyond the far view's 1 km would be a layer of their own there.
