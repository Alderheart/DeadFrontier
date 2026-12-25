# Decisions

The big choices and why they were made, newest first. Add an entry when you choose between real alternatives or drop something. When a decision is replaced, keep its entry and add a line saying what replaced it.

A small choice that belongs to one function is better as a comment there.

## 2026-12-25: Water is cut out of the drawn ground, and a bridge is a deck between its ends

Mark asked for a pass on rivers, which were flat blue shapes draped over the hills, and for bridges of several kinds. Roads on bridges dipped into the valley under them.

- **The hole for water is cut into each chunk's drawn ground, and the height lattice stays as it is.** Lowering the lattice was the other way. At 4 m it cannot make a bank, a stream 2 m wide would fall between its points, and everything that reads `Terrain.at()` would have needed to learn about water. The cost is that the land's height in water is not where anything stands, so wading asks `Waters`.
- **Water stands a fixed drop below the lowest land near it.** The map does not give water levels. USGS heights show a large river's own top, so this follows the real river down its valley. A level found by walking each water's whole outline would be truer for lakes, but an outline spans tiles that are not loaded yet.
- **Deep water still stops everyone at the bank; streams are waded.** Mark has not said what water does to people, zombies and cars. Swimming would need its own movement, animations and rules for zombies and the server, so that waits for him. Wading costs nothing: nobody has gravity, so a stream's bed is one more height in `Town.height_at()`.
- **A bridge's deck runs straight from the street's height at one end to the other.** No arching, and no heights from the map, which has none. Long real bridges often rise in the middle; ours do not.
- **Roads over deep water are bridges even when the map does not say so.** Otherwise the road would lie on the riverbed. The same is not done for streams: most small roads cross them on a pipe, so the stream stops at the road instead.
- **The kind of bridge is made up** from the kind of road, the length and the place's seed, as the map rarely says. So a real truss bridge may be drawn as beams and the other way round. A bridge marked by hand, as buildings are in `backend/buildings.json`, would be the way to match a real one.
- **Paths stay flat.** A second level of navmesh on decks would let zombies tell on from under. It is a large change to how paths are found for a case that is rare today, so a zombie under a bridge waits below its target.
- **Nobody leaves a deck except at its ends.** With no gravity, stepping off the side would leave a player standing in the air or dropped 10 m at once. Tall invisible sides were the cheap answer; falling is Mark's to decide.

## 2026-12-25: Power poles are seen from afar, and small things fade in

Mark saw power poles pop in while walking, and asked for them in the far view and for things to fade in when they load. A pole is the tallest thing on a street and stands against the sky, and until now it came with its chunk, 64 to 128 m off.

- **Far poles and cables are lines, not models or pictures.** A pole's model is some hundreds of triangles, and a picture of one on a card would turn its crossarm with the player. Three or four thick lines that face the camera look the same from 64 m, and the cables were lines already.
- **Only the cells around the player have them, and they thin out to nothing by 190 m.** Past that a pole is under a pixel wide. So they cost about 4,600 vertices around the church in Erwin, whatever the view distance, and they come out of the air gradually by distance, which is what was asked for.
- **What the far view lacks fades in by time, with a dither pattern, when its chunk is built.** Fading by distance would need no state, but a chunk is not built at a set distance: it comes when the player crosses into the next one, and later when the game is busy. Real see-through blending would need these meshes sorted and drawn without depth. The pattern costs nothing more in shaders that already leave pixels out, which most of them did.
- **Buildings, ground and trees still swap in one frame.** The far view draws them where the chunk will, so there is little to see, and fading the chunk in while the far version is taken away would leave a hole for that moment. Fading one out as the other comes in means telling the far shaders how far each chunk has come. Not done until the swap is what bothers someone.
- **Not faded: sidewalks, driveways and road paint,** which lie flat and are seen at a low angle from that far, and shadows, which the far view never has.

## 2026-12-25: Damage is painted by the shaders, and holes in walls are windows

Mark asked for buildings that have deteriorated, and left it to us whether as flat textures or as missing parts. It is both.

- **The shaders of walls and roofs draw the damage** from one number in the alpha of each building's color. Extra pictures for damage would have had to be loaded and drawn over the walls. This way there are no more draw calls and nothing repeats, at the cost of a few more sums for each pixel. How much that costs on a phone was not measured.
- **A hole in a wall is a window without a frame.** Walls, bullets, sight, furniture and the game server already deal with open windows, so all of them agree on holes without new code.
- **Nobody walks through a hole.** Zombies' paths and floor plans would have to know about every one, and houses could no longer be shut. A breach to walk through would be a doorway, and could be added as one.
- **Wear depends on the place, not on the run**, as the shape of a building does. The map stays the same place to return to.

## 2026-12-25: Towers have all their floors, but only those near you are built

Mark asked for the three-floor limit to go: "there should be basically no floor limit". The view from above, which was the reason for it, is gone. This replaces "Tall buildings stop at three floors outside too".

- **Only the floors next to somebody are built.** A floor of a big building has some 40,000 to 60,000 triangles of furniture, and takes 100 to 130 ms to make on a desktop, so forty at once would be far too much for a phone. The three lowest are built with the street as before. The rest are a shell: one flat piece for each wall, however many floors it covers, and a picture for each window. In the test town, 37 such floors came to about 2,800 triangles. The floor someone is on and the ones above and below are made real (`UpperFloor`), and the shaders leave the shell out there.
- **Floors from the third up share one layout.** Real towers repeat too, planning a tower costs no more than planning a house, and the stairs line up by themselves. Furniture, bodies and zombies differ from floor to floor.
- **The shell is solid.** A player can reach a floor before it is built, and would otherwise walk out through its walls.
- **Climbing only the lower floors** was the other way to keep it cheap, and would have been the fallback had this been too slow.
- **Where the map has a height but no floors, the height is divided** by 3 m a floor for homes and 3.5 m for others. Churches and warehouses are high halls, so theirs never counts for more than three. `HouseRules.MOST_FLOORS` (200) is only there for mistakes in the map.
- **Not done:** elevators; a building that gets narrower further up is as wide as its base all the way; rooms high up cannot be seen into from the street or from another tower. Not measured on a phone.

## 2026-12-25: Tennessee is loaded ahead instead of Illinois

Runs start in Erwin, so Mark asked for Tennessee's map data to be loaded ahead, and said that Chicago's can go. All of Illinois went, as it was loaded only for testing around Chicago, and its list of hospitals went with it. Chicago can still be played: its map is fetched when somebody first goes there, like anywhere else. North Carolina stays.

## 2026-12-25: What stands around a building belongs to the building

Mark asked for the Iona Street section of Erwin, with more decorations outside that can be used again, and five new kinds of furniture. Most of that section is a warehouse with its yard, a utility office and their parking lots.

- **Lots, fences and objects are details of the building they belong to**, in `backend/buildings.json`, as its door and walkway are. A separate list of places would have needed its own way through the backend and to the game server. The cost is that a lot between two buildings has to go to one of them.
- **Loading doors are drawn on the wall and do not open.** Real openings would have to be in the floor plan, and the hall already has its front door.
- **Seven houses are marked as gone.** The map and Overture still have them, while the pictures from the summer of 2026 show the warehouse's yard there. Editing OpenStreetMap would fix it for everyone, but takes until its next extract, and is Mark's to decide.
- **The warehouse is a single long building**, drawn as an outline over the map's shorter one. In parts it would have had a wall through its hall.
- **Five kinds of furniture**, by how many kinds of building can use them: lockers, a workbench, a vending machine, a wooden crate and a first-aid cabinet. All can be looted, and all have something that opens.

## 2026-12-25: The touch controls from the view from above are gone

Mark asked for Two sticks and Tap to shoot to go. With them went the aiming line, the strong aim assist, and drawing the player off to one side. The rest of the view from above stays until Mark says so. With thumbs it now has only the stick and the fire button there, and no way to aim, which is enough for the tests that use it.

## 2026-12-25: The browser prepares only the shaders that are drawn with

Mark reported that friends who joined by a link seemed stuck, and then that it worked but took very long. A browser that had never played spent most of the freezes on shaders: Godot has every variant of every material prepared as soon as the material turns up, one by one, 228 programs of which the game draws with 82. The backend answered a joiner in 0.15 seconds. In a browser without a graphics card, loading went from 25 to 16 seconds. It was not measured on a friend's own computer.

- **A script in the page changes what WebGL does** (`frontend/web/late_shaders.js`). Godot has no setting for this in its browser renderer. Building our own version of Godot would be cleaner, but has to be repeated and compiled for each new version. The script depends on how Godot asks about its shaders, so an upgrade can break it, and then removing its line from `export_presets.cfg` brings back the old way.
- **Things may be missing for a moment instead of the game freezing**, where a shader is first needed during play.
- **Fewer materials** would help too, but most of the 228 were variants nobody asked for.
- **Someone joining asks where to begin before building anything.** Before, they built the streets at the game's start, and then those around their friend if that was far away.
- **A loading screen covers the streets until all of it is ready.** The picture used to stand still with weapons in the air, which looked like being stuck.

## 2026-12-25: Streets are graded first, and every building has its own floor

Mark saw the first hills and said the roads were "really bumpy unlike real roads", with half a road bumpy and the other half flat. The ground was levelled to each building's floor for 6 m around it and eased back over 8 m more, and that reached into the streets. A quarter of the street near the church in Erwin was 8 cm or more off the land, up to 2 m.

- **A street is as high as the land under its middle line, level from side to side**, out to a lattice square past its edge. Real streets are cut and filled like this. Levelling less far around buildings would have left the bumps smaller but still there, as a building 3 m from the curb is common.
- **Streets win over buildings.** A building beside a street takes the street's height as its floor, the highest along its front, so that the street never has to dip for it and doors open at the pavement. Taking the land under the building's middle, as before, left doors a meter above their walkway on a slope.
- **It is dug at most half a meter into the hill behind it** (`Terrain.DIG`). Deeper, the buildings behind it stood on banks.
- **Buildings that share a wall no longer share a floor.** One floor for the brick church's block put it 2 m above one of its streets once the street was smooth. Each building now stands by its own street, and `WallFinishes` works out what neighbours cover from real heights: a lower neighbour covers a wall up to where its own walls end.
- **Where streets meet, each counts by how near its middle line is**, steeply, so that only the crossing itself is shared. On a steep crossing one street still tilts. Solving all streets of a town together would be exact, but the map arrives tile by tile.

## 2026-12-25: The land has the real heights of the USGS, and everything stands on it

Mark asked for real elevation of the US, with buildings, roads and everything else fitted to it. Until now the world was one level plane.

- **Heights come from the USGS's 3DEP service, a small grid for each map tile.** The backend asks its image service for 129 by 129 heights over a tile, one about every 15 m, and keeps them like the tile's other extras. They are public domain and cover the whole country from one address. The files of the finer surveys (1 m, 10 m) are hundreds of megabytes each, and the game could not show more than this: a tile's heights come to about 15 KB. Terrain tiles made for web maps (Mapzen's Terrarium on AWS) cover the world, but at this zoom they are the same US data and coarser data elsewhere. So outside the US the world stays level for now.
- **A grid has 129 points so that neighbours share their edges.** Both tiles have the same heights along the line where they meet, and the curve through them (Catmull-Rom) uses only those there, so the land has no step at a tile's edge whichever tile is read first.
- **Heights count from the game's starting place**, which the backend works out and puts on the game. Erwin is 510 m above the sea, and numbers that big would cost the precision of everything drawn. Everyone in a game has the same zero, and the game server gets it too.
- **The ground is triangles on a 4 m lattice, and everything asks those triangles.** One surface is drawn, stops bullets and carries people. The alternative, asking the smooth curve for people and drawing triangles, leaves feet a little in or over the ground.
- **A building stands level, and the ground is flattened around it** to the lowest floor nearby. The other ways are worse: floors that follow the slope need every room, stair and piece of furniture tilted, and a level building on untouched ground has the hill coming through its floor on one side. Real builders flatten the lot as well. Where the ground falls away, the outer walls go on down like a foundation.
- **Buildings that share a wall share a floor.** Real rows step down a steep street. But what two neighbours hide of each other's walls, and where a roof meets a higher wall, is worked out by plain heights above the floor (`WallFinishes`, `RoofMaker`), and all of that would need real heights. On most streets a row is short and the step would be small. It is the first thing to redo if a steep downtown looks wrong. Replaced the same day: see "Streets are graded first, and every building has its own floor".
- **Meshes of a building are made at 0 and lifted afterwards, on the phone's processor.** The floor's height goes into each vertex (`CUSTOM0`), for shaders that need the height above the floor. The other way, leaving meshes at 0 and lifting in every shader from a texture of floor heights, would touch each of some twenty shaders and every collider and light anyway.
- **Flat things are cut along the ground's triangles** (`Terrain.drape()`). A road is a few long triangles, and only lifting its corners would let it cut through a rise or hang over a dip. Cutting makes it lie on the ground exactly, a few millimeters above it as before, and costs more triangles only where there are hills.
- **People still have no gravity and paths are still found flat.** Heights come from `Town.height_at()`, now over the ground. So the ground's collider is not on the layer that stops people, or they would catch on every edge of it. It does stop bullets, sight and falling bodies. Slopes do not slow anyone down.
- **From afar the land is coarser and not flattened for buildings** (16 m, the land as the tiles have it). Flattening needs every building near every point, which is too slow for the hundreds of chunks in sight, and at that distance a house standing a little into a slope looks right. The cost is a small shift of the ground around buildings as a chunk takes over.
- **Not done:** hills past the far view, which is where mountains would show; bridges, which dip to the land under them; slower walking uphill; and it is not measured on a phone. A chunk on a hill has about a thousand more triangles of ground and its roads are cut finer.

## 2026-12-25: On a bad connection the phone goes on by itself, and is corrected afterwards

Mark shot a zombie that did not move, and died to something that was not there. A connection that stalls for a few seconds does both, though nothing recorded whether his had: the phone's zombies stood where they were last heard of, while the server's went on and attacked. He asked for the phone to keep running by itself and go back to what the server says if the two differ too much. This is known as client-side prediction with server reconciliation.

- **The phone's zombies think for themselves in a gap**, with the code they have anyway. Carrying on in a straight line would have been simpler, but they would walk through walls. They only do so in gaps, as doing it all the time would show attacks that the server then takes back.
- **The server hurts nobody whose phone cannot show it.** A hit counts once the phone has heard of the moment it landed. A phone could pretend to hear nothing, so this lasts 10 seconds in all, and comes back slowly.
- **It ends after 5 seconds**, when the game stands still as it did before after 2. The longer both go on apart, the more has to be undone.
- **What a phone sends in a burst is played back by the phone's own time.** Otherwise the server refused shots because a reload had not finished on its clock.

Not done: friends stand still in a gap, as nobody knows where they go.

## 2026-12-25: Quiet gaps between gusts

The wind loop sounded constant even with the volume lowered indoors. Each gust now ends on its own. The map already indexes building bounds, so counting nearby buildings during a gust gives a rough measure of shelter without casting rays every frame.

The same heavy beat stood out across all three walking surfaces. Left and right shoe recordings replace the added bass hit. A longer stride and a lower level leave room for approaching zombies.

## 2026-12-25: Far buildings are flat cards that draw their own box

Mark asked for far away buildings and trees to be flat and not 3D. Trees were cards already. Buildings were bare walls under a roof, and made up 86% of the vertices of a far cell.

- **A card for each block of a roof, not one picture for each building.** A picture would have to be drawn for every building and kept, and a town has thousands. The card carries the box instead: which way the ridge runs, how long and wide it is, how high its walls and how much its roof rises. The shader works out what that box looks like from the camera, so a card needs no picture and looks like the shape it stands in for. From the street the two differ in about one pixel in a hundred.
- **Flat from 200 m, shapes nearer** (`FarView.FLAT_FROM`, our number). A card turns to face the player, and has no depth: close by, the far end of a house is not smaller than the near end, and the house turns as the player walks past. At 200 m a house is about 3 mm high on a phone, and neither shows.
- **Only the cells around the player have shapes at all.** Hiding a shape in the shader would still send its vertices to the phone. So a cell far off is made with cards alone, and made over when the player comes near. Standing at the church in Erwin, that leaves 21,500 vertices of the far view's 36,500 at 500 m, and 47,500 of 103,000 at 1 km. The chunks around the player are several times that, so it is not measured to be faster on a phone.
- **It does not save draw calls.** A cell is two meshes either way. Painting everything far off onto one ring around the player would save those too, but the ring has to be painted again as the player moves, and things on it slide against each other between paintings.
- **Steeples stay shapes.** They are thin, few, and seen from farther than anything else.

## 2026-12-25: Every building gets decorations, but not those set by hand

Mark asked for two more blocks of Erwin, with models that can be reused, and for the rest of the map to use them. Until now a detail such as a steeple showed only where someone had picked it.

- **`Decorations` picks for the others**, by the kind of building and its place, never by the run. The alternative, writing picks for every town into the backend, would be a lot to load and to keep up.
- **A building in `buildings.json` gets only what is written there.** Otherwise a real shop without an awning could get one, and each entry would have to say "none" to everything. The backend adds the mark `by_hand` to each, so nobody can forget it.
- **What Mark picks in the game changes only that detail.** The rest of the building's default look stays, so nothing else jumps when one thing is picked.
- **Five kinds of furniture**, by how many rooms can use them: store shelves with goods, a sales counter, cardboard boxes, a filing cabinet and a potted plant. Goods on a shelf are a mesh of their own, so that a shelf can be empty.
- **Shops have at most 64 shelves in their aisles**, and tins have six sides. A big shop came to about 85,000 triangles before that, as much as the whole street.
- **Sidewalks downtown reach the shops.** The rule that sidewalks keep off buildings stays for houses. Real main streets are paved up to the wall, so a building with a shop front, awning or cornice paves the ground up to a street close by.

## 2026-12-24: Supplies use the bars already in the inventory

The five new survival supplies use the existing treatment gesture instead of a second menu or a new hotbar control. Mark asked for the items, but has not set their balance or how to find them. For this pass the defaults are +35 hydration for water, +30 food for beans, +15 food for chips, +15 HP per bandage and +5 HP per bandaid. The original field dressing keeps its +20 HP and its id. Water and chips use two vertical cells; the small supplies each use one. These are game values, open to tuning. A use spends one item; no new wound system, empty containers, loot tables, or held models in that initial pass.

The follow-up adds held models and timed use for supplies (including field dressing). It uses the existing attack control and the two hand slots, with 1.7–3.4-second gestures, slowed walking, and interruption without a spent item. No new control, loot source, or empty-container system. The server validates start and completion using the same SupplyUse rules; the instant inventory gesture remains for explicit targeting.

## 2026-12-24: Real tree cover alone decides how many trees grow

Mark asked for real tree data to decide the density, and for 10% more trees on top. The Forest Service map used so far ([2026-12-22](#2026-12-22-tree-density-comes-from-the-forest-services-canopy-map)) was averaged over about 240 m, could only add trees, and trees grew only along streets and where the map has a wood, park or yard. Around Erwin it has none of those, so its wooded hills were bare.

- **The tree height maps of Meta and the World Resources Institute** (CHMv2, CC BY 4.0) replace it. They show single trees, at about a meter, and cover the world. Next to an aerial photo of the church in Erwin they were right about nearly every group of trees. The two sources agree on where trees are, but the old one misses many in towns (15% cover in Oak Park against 36%).
- **The data counts both ways.** A leafy place gets more trees and a bare one none, so streets in Phoenix and around the church in Erwin lost trees they do not have. Trees no longer need a mapped wood or yard to grow in.
- **Each tree stands for 98 square units of real cover**, a crown of about 8 m, though the game's crowns are smaller. Matching the shade instead would take several times as many trees, too many for phones. This way a full wood has about 45 trees in a chunk, as it could before.
- **Density, not single trees.** The heights would allow a tree for each real one, at its place and height. That is far more to download, and was not asked for.

Trees in 1 km around, before and after: Erwin 771 and 5,317, Oak Park 1,354 and 3,494, Portland 1,213 and 1,659, downtown Chicago 644 and 526, Phoenix 768 and 272. In a wooded part of Erwin a view went from about 45,000 to 80,000 triangles, and from 73 to 78 draw calls. That is still under what the church's street takes.

## 2026-12-25: What is searched opens in the inventory

We asked Mark whether things should show in a panel or lie inside the drawer to be picked up. Mark has not answered, and we went on with the panel, which was our suggestion. Things here have sizes and must be fitted into pockets, so a player needs to see their pockets while choosing. Small things in a dark drawer would also be hard to hit with a thumb. If Mark prefers the other way, `Containers` and the server's part can stay.

- **The container takes the place of the body** in the inventory, so that both fit a phone.
- **A container is a piece of gear that nobody wears.** Then moving, turning and swapping work as they do between pockets, on the phone and on the server, with no rules of their own.
- **What is inside is decided when it is first opened**, not when the building is made. A server would otherwise fill thousands of cupboards nobody looks into.
- **Friends share what there is.** Each finding their own would need no waiting, but the same cupboard would then hold different things for two people standing before it.

## 2026-12-25: The yellow on loot is drawn by the shaders of furniture and cars

Mark wants lootable furniture highlighted in yellow. The usual outline is a second, slightly bigger copy of the thing behind it. Furniture stands against walls and in rows, which hide most of such an outline, and each copy costs a phone more to draw. Instead `Loot` marks the pieces when their model is read, and the shaders draw a yellow line along their edges and a light tint over them, at no draw call more.

- **It fades out between 9 and 15 units.** Otherwise every window and parked car down a street would glow.
- **It shines a little by itself**, so that it is found at night.
- **What is highlighted** is whatever has a drawer or door, and racks, boxes, store shelves, filing cabinets and cash registers. Bookshelves and shoe racks are not. Mark named the kitchen set, nightstands, desks, racks and boxes; the rest is our choice.
- **A trunk's lid is a mesh of its own**, as drawers are: the hatch on an SUV or minivan, and the tailgate of a pickup. There is no hollow under it yet, so it cannot be shown open.

## 2026-12-25: Drawers and doors are meshes of their own

Mark wants looting next, and asked for furniture with drawers first. Drawers used to be painted on the front of a box, which looks flat in first person and can never open. Now each drawer and door is a mesh of its own over a hollow body, and `FurnitureRules.OPENS` says how it moves. The closed pieces still go into the one mesh of a floor, so they cost no draw calls. Whatever opens one later can leave that piece out of the mesh and draw it by itself.

How looting works came later that day: see the entry above.

## 2026-12-25: Far off, the map is drawn in plain cells and not built in chunks

Mark asked for a long draw distance that a phone can still run. He suggested that past some range the map be "a lower detail interpretation of what it should look like", with detail filling in as the player comes near, and no zombies there. He also pointed at the sky as the place for forests, mountains and a skyline.

A chunk is everything in 64 m of town: rooms, furniture, colliders, paths for zombies, fences, plants. Seeing 500 m that way would take about 250 of them, all to be built and kept in memory. So the far view (`FarView`, see the game guide) draws only what shows from a distance. Measured at the church in Erwin, from the street and looking each way:

| Seeing | Chunks | Far cells | Draw calls | Triangles |
| --- | --- | --- | --- | --- |
| 62 m, as before | 11 | none | 130 to 145 | 70,000 to 125,000 |
| 500 m | 11 | 16, with 324 buildings and 635 trees in 37,000 vertices | 155 to 205 | 85,000 to 165,000 |
| 1 km | 11 | 60, with 861 buildings and 1,910 trees in 103,000 vertices | 190 to 225 | 100,000 to 167,000 |

Part of what 500 m adds is the chunks themselves, whose far ends the fog at 62 m used to hide. None of this is measured on a phone.

- **Chunks are built only next to the player, however far the fog is.** The second ring that the fog slider asked for past 64 m is gone. Its farthest setting, 126 m, kept 32 chunks and drew about as much as 1 km does now.
- **A cell holds its chunks' things for good, and the shaders leave out the chunks that are built.** Making a cell anew whenever one of its chunks comes or goes would cost time just when the phone is busiest, and could not be in the same frame, so houses would be seen twice or not at all. One small mesh for each chunk would be sixteen times the draw calls. The list of built chunks is 16 numbers, and the swap is exact.
- **A cell is 4 by 4 chunks.** Bigger ones are fewer draw calls but more to make at once, and more of what is behind the camera gets drawn. At 256 m there are at most 60 of them.
- **A far building is what its chunk will build, short of the rooms.** Its roof and walls come from the code that draws them nearby. Which part of a house has a floor above was the hard one: only the floor plan knew, and a plan takes about 5 ms on a desktop. Without it every house with a low wing, one in five in Zelienople, was a full box from afar and changed shape when its chunk was built. `HousePlan.foresee()` now tells it from the plan's first step, in under half a millisecond, and gave the plan's own answer for all 455 buildings it was checked on there.
- **Its colors are worked out, not picked** (`FarLook`). Picked ones drift whenever a picture or a shader changes, and then a house changes color at the moment its chunk is built, which is the one thing nobody must see. `tools/check_far_colors.gd` compares the two on a screen.
- **Trees are pictures of the game's own trees on cards that face the camera,** one picture for each kind, made by `tools/make_far_trees.gd`. That is two triangles a tree. Crossed cards show their edges from above, and a small mesh for each tree would be most of the far view's vertices. Trunks are darkened in the picture, since a card has no crown to shade them.
- **Nothing far off casts a shadow.** The sun's shadows end long before the far view begins.
- **No zombies past the chunks,** as Mark said. They still appear about 60 m away, now in clear air and not in fog.
- **The slider goes from 30 m to 1 km and starts at 500 m.** These are our numbers. Every cell needs its map tile read, a tile is 2.7 km wide, and at 1 km no more than four are needed. The setting is kept under a new name, so that nobody stays at the 62 m they never chose.
- **Not built yet: a layer in the sky** for hills, woods and a skyline past 1 km, which is where Mark saw those.

This replaces "The fog slider ends at 126 m" below.

## 2026-12-25: Fences are built board by board

They were boxes with a picture of a fence on each side and on top. That was cheap and fine from high above, but in first person the player looks down on them from close by, and saw the flat strip on top and both pictures through each other. A better picture could not fix that, so every picket and baluster is now a solid shape. The gaps in board fences are still painted, because only their tops show. Fences that the map marks are drawn as low board fences, since it does not say what they are made of.

The streets built around the player hold about 36,000 more triangles for it in a small town, a fifth more than before. Building a chunk takes no longer, since panels are copied. If phones struggle, draw the old boxes for fences far away.

## 2026-12-24: Ceilings follow the rooms, and one room can have a high one

Ceilings were right for the people, but rooms are drawn about 16% bigger than people, so they looked low, and a church hall had the ceiling of a bathroom.

- **Everywhere they rose to look like 9 feet for the size of the room.** Doorways and windows kept their size, as those fit the people. Stairs kept their length and got a little steeper: longer ones cost some houses their upper floor.
- **A high ceiling is a detail of a building** (`ceiling` in `BuildingDetails`), like its steeple. Only the main room gets it, and the rooms behind keep usual ones under the same roof. It is only for buildings of one floor, as a floor above would have to move up, and stairs, sight and zombies all count on floors at even heights.

## 2026-12-25: A building can be split into its real parts

The brick church on Love Street is one outline in the map, but in truth two churches with classrooms between them. With one choice of windows for all of it, the classrooms had stained glass, which Mark noticed. Windows for each wall would have fixed only that. The parts also differ in floors and roof, so each is now a building of its own. The price is that they do not connect inside.

Churches also get gables on ends that face north. The rule against those is from when the camera looked down from the south.

## 2026-12-25: The full map draws far places from a light copy of the map

The game only has the map tiles around the player, and Mark wants to drag the full map anywhere. Reading far tiles the usual way would fill a phone's memory with sidewalks, trees and gardens nobody walks to, and make the backend look all of that up and fix it for the game. A picture of the map from elsewhere would not match the game's look or its buildings.

- **`WorldMap.only_outlines` reads the same tile with the same code, but only ground, streets, paths and buildings.** What is kept is a few flat meshes for each tile.
- **It is redrawn only when something changes,** at the size of its own pixels, because the shader is too slow for a phone's whole screen in every frame.
- **Sharing with the admin site's map was no option,** as that one is a web page.

## 2026-12-25: Jersey 25 for all text, in two sets of sizes

Mark did not like Departure Mono in the game after all, and picked Jersey 25 from six fonts shown on the game's real screens. The others were Galmuri11 Bold, Pixel Operator in regular and bold, Geist Pixel and Chakra Petch.

Mark also asked for different sizes on phones and computers. The screen is laid out as 540 units high on both, but on a phone that is only about 7 cm. So phones get text about a quarter larger. The other way was to scale the whole interface, but on a phone the buttons and slots already have the size a thumb needs, and there is no room for larger ones. What decides is whether the player uses fingers or keys, not the size of the screen, because the game already knows that.

## 2026-12-24: Power poles are made up along streets

Mark asked for electricity poles with cables between them. The map has hardly any poles, so they are made up from the streets, like sidewalks, and the real ones of a place can be put by hand.

- **A line on every ordinary street, on its north side.** A side picked at random for each street would look livelier, but the map cuts a street into pieces, and each would pick its own.
- **A tile decides alone where its poles stand,** so that everyone in a game gets the same ones whichever tile comes first. Only the one cable across the edge waits for both tiles.
- **Cables are flat strips that turn to the camera,** one mesh for each chunk. Round ones cost several times as many triangles. Real thickness breaks up into dots a few poles away, so far cables stay about a pixel wide and get fainter.
- **None run to houses.** They would have to find a way past trees and roofs for each house. Nobody has asked for them.

## 2026-12-24: The admin site's map is drawn from the game's own tiles

Mark wanted a map on the admin site with the areas designed by hand in red. A map library such as MapLibre would draw a finer one, but it is a large package in a backend that has none. The page reads the vector tiles the backend already keeps instead, so the outlines are the ones the game builds from.

- **Red is worked out, not ticked off.** A building counts once anything about it was set in `buildings.json` or in the game's admin menu, so the map cannot fall out of date. It does not say whether a place is finished.

## 2026-12-24: Color, floors and no garage are details too

Matching the church's block needed three things the map does not know: what color walls are, how many floors a house has, and that it has no garage. The game made these up, and a yellow house with a garage stood beside the church where a green one stands.

- **Nine colors with names,** instead of any color. They fit the style, are easy to pick on a phone, and one works on every material.
- **A building the map lacks can be outlined in `buildings.json`.** One house on the block is in neither OpenStreetMap nor Overture, and we measured it on a USGS aerial photo. Once the map has it, the map's outline wins and the details carry over. The admin menu cannot draw one, as that takes a photo to measure on.

## 2026-12-24: Parts of buildings are details, made in code

Mark wants the church in Erwin to have its columns, steps, steeple and stained glass, from parts that other buildings can use too. One model of the church would look closest, but would fit nothing else and have to be loaded. So each part is a detail like the walkway, one word for each building, and the phone works out its size from the wall and roof it is on.

- **The floor inside stays on the ground.** Real steps lead up to a raised floor. Raising it would move every wall, window, roof, stair and piece of furniture of that building, and its other doors would need steps as well. Instead two small steps go down again behind the door.
- **Three steps, not the real six,** because of that: more would be a pit behind the door.
- **They need a front door that was put by hand,** like walkways. Others can still move while the map comes in. Picking one in the admin menu keeps the door where it is.
- **They show in the next run,** also the steeple, as everyone in a game must see the same.

## 2026-12-24: Places made by hand are a file in the repo

Mark picked a church in Erwin, Tennessee as the first place to match, with its door and walkways. Saving it in the live database would have been the least code, but then it is in no version of the game that can be gone back to, and tests and other machines do not have it. So it is in `backend/buildings.json`, and what is picked in the game is laid over it.

- **Positions come from our own map data and public aerial photos** (USGS, which are free to use). Google Maps is only for looking at what is there, as its terms do not allow tracing or copying it.
- **Only a few points are stored for each building.** How a walkway is laid is worked out on the phone, so it costs nearly nothing to load.
- **Walkways appear only where one was picked.** Giving every house one is possible, but nobody has asked for it.

## 2026-12-24: Details of buildings travel with the map tile

Mark wants real buildings corrected by hand, with more and more detail, served fast. Asking the backend when the player walks into a building would be simplest, but walls are seen from down the street and rooms are planned ahead. Changing the stored map data itself would be lost at the next monthly update. So the backend stores only what was changed, by tile, and sends it as one more part of each tile, which browsers keep. A tile nobody touched costs no request. 3,000 changed buildings in one tile take the backend about 3 ms and add 25 KB to a tile of about 180 KB.

- **The type waits for the next run.** It moves walls, and the game server and every phone must have the same ones. Moving them in a running game would mean replanning the building, its garage, driveway and yard on every phone at the same moment.
- **Saving needs a key from the admin site.** Everyone who plays has the admin menu, and nothing proves who a player is. A password in the game would have to be typed on a phone, and a list of players would need accounts.
- **The map hardly knows what buildings are made of.** Overture has it for 3,042 of 8.8 million buildings in and around Illinois, and a type for about one in six. Where it is silent, the game goes on picking by the kind of building and its place.

## 2026-12-24: The fog slider ends at 126 m

Replaced on 2026-12-25 by "Far off, the map is drawn in plain cells and not built in chunks": the slider now goes to 1 km, and no second ring of chunks is built.

Mark asked for the fog's distance as a setting.

- **Two rings of chunks at most.** 126 m is as far as two rings are sure to reach. A third would be 49 chunks around the player instead of 25, all to be built and kept in memory.
- **The usual distance stayed at 62 m,** so nobody's phone has more to do than before. Past 64 m the second ring is built, for about a third more to draw. Near fog draws less than usual, which helps a slow phone.
- **Far streets have no zombies yet.** Filling them would use up the most zombies a phone can have, and leave too few near the player.

## 2026-12-24: One light is both the sun and the moon

A second light with shadows would double the cost of shadows on a phone, also while it is faint. So the same light goes out at sunset and comes back in the east as the moon. The sky and the haze carry the rest of the night.

Nobody can switch on a lamp yet, so nights are a dark blue in which streets and rooms can still be made out, and not black. They pass twice as fast as days, in 12 minutes, and a game always begins by day. Mark has not ruled on these three.

## 2026-12-24: Places shrank to fit the people in them

Places were drawn at 2.2 times life size, and people and furniture at about 1.2. From above that gave room to see and aim. At eye level a bedroom had the floor of a small hall, with a normal bed lost in it. Mark asked for about one scale for everything.

- **The map shrank, not the people.** Making people and furniture bigger would have changed every speed, reach and gun, and the size of every texture's pixels, for the same picture.
- **1.4, not 1.2.** At the exact scale of the people, halls and bathrooms are so tight that a zombie cannot get past the furniture, and the camera is always against something. Most first-person games build a little too big for this reason.
- **Halls got 7% wider in real meters**, and rooms may leave out a chair or a nightstand sooner, since people and furniture take up more of a room than before.
- **Sizes in world units that measure the map** (sidewalks, curbs, painted lines, gates, what a minimap pixel covers) shrank by the same share. Those that measure people, cars, trees, walls or how far zombies notice did not.

The price is that about two thirds more houses stand near the player, so there is more to load and draw at once.

## 2026-12-24: Ctrl is pressed to crouch, not held

Mark asked for Ctrl to crouch. In a browser, Ctrl and W close the tab, and a page is not allowed to stop that. Holding Ctrl while walking would end the game all the time. So one press crouches and the next one stands up, and W is then pressed alone. If the two do meet while the mouse is caught, the page has the browser ask before it closes (`head_include` in `export_presets.cfg`). Tried in Chromium with real key presses.

Asking alone would have interrupted every walk in a crouch. Locking the keyboard, which lets a page have Ctrl and W, only works in full screen and not in every browser.

## 2026-12-24: A jump does not move the player's place

`Player.global_position` stays on the ground during a jump, and `Player.lift` says how high the feet are. The height of that place says which floor of a house someone is on, for walls, zombies, furniture and the server, and none of them should think that a jumping player has left it. The price is that a jump gets nobody over anything. That would need to know how high each fence and piece of furniture is, on the phone and on the server.

## 2026-12-24: The minimap turns as a finished picture

Mark wanted the way the player looks at the top. Drawing the map anew at each angle would keep its pixels upright, but every edge would crawl whenever the player looks around, which in first person is always. So the map is still drawn with north up, in whole pixels, and only the finished picture is turned. The price is that its pixels stand at a slant.

## 2026-12-24: Closed buildings are no longer dimmed

A see-through layer over every building took half the light from its rooms until the player went in. That was for the view from above, where rooms lay open to the camera. At eye level it only made a room behind a window or a door change brightness as the player walked in, so Mark had it removed. It was taken out of the view from above as well, which nobody plays any more. Light from windows and lamps is a separate matter, for later.

## 2026-12-24: Zombies see ahead of them, not all around

They noticed the player from 6 to 14 m in every direction, which suited a view from above. At eye level it meant that nobody could sneak up on one, and that they missed a player standing in plain view a little farther off. Mark agreed to change both.

Each type now has a field of view of 130 degrees and sees about 1.6 times as far. A standard zombie then watches about as much ground as before, so the streets are about as dangerous. Muscular ones and crawlers gained less, because Mark's rule is that a gunshot carries farther than sight, and the quietest guns are heard at 18 m.

Idle zombies used to drift round all the time. Nobody can sneak up on something that keeps spinning, so they now stand still and turn now and then.

## 2026-12-24: Mix the layers before the game ships

A gunshot has a crack, a lower blast, a mechanical click and short reflections. Mixing these into one sample keeps them together on a slow phone and leaves room for the next shot. Reload clicks stay separate because the hands can stop mid-reload. The phone keeps eight players each for close sounds and sounds in the world so a crowd cannot cut off a reload.

## 2026-12-24: The admin site draws the models itself, from what each build writes

Mark wanted every decoration and world object in one place, with a way to make versions of each. Pictures, as for the zombies, cannot show a color or shape somebody just picked, and get out of date. Running the game itself in the page would look exactly right, but it is a download of many megabytes and cannot fill a page with small pictures. So each build writes the meshes out, and a small WebGL viewer without packages draws them with copies of the game's shaders. Those copies are the price: a change to how a shader colors things has to be made in both.

- **Trees and bushes come in eight shapes each**, grown by the game's own code. Any seed would need that code in the browser too.
- **Saved versions are only a choice of what a model already allows.** They are in the database and `/api/variations` serves them, but nothing places them yet: the current map stays as it is, and the areas made for each run will pick from them.
- **Models that no script makes have a folder of their own**, as scripts overwrite the big model files.

## 2026-12-24: Sway moves the gun, not the view

Mark wanted shots down the sights to be exact, with sway instead. The whole view could have swayed, as through a sniper scope in many games, but a view that never rests is tiring on a phone and can make people sick. So the gun drifts about on the screen, turned about the eye so that its sights stay in line, and shots go where they point. The player sees the miss coming and can wait or correct, which chance never allowed.

The help that snaps a thumb's shot to a zombie is off behind the sights. It reaches further than the sway, so on a phone the stat would have done nothing.

## 2026-12-24: Recoil moves the aim, and the crosshair is the real circle

Mark asked for vertical and horizontal recoil, a standing and a moving accuracy, and a crosshair that shows the result. Until then a shot only threw the hands back and left the view alone. Recoil could have stayed in the hands, or only widened the crosshair, but then the numbers would mean little: how far the gun jumps has to be how far the next shot is off. So the view jumps with it. It settles back by itself, because thumbs are too coarse to pull it down after every shot.

- **Shots land anywhere in a circle, no longer in a square**, so that the crosshair can show exactly where they may go. On average they stray as far as before.
- **The crosshair on a computer is only drawn smaller**: thinner, with its lines inside the circle instead of round it. Shots are as accurate on both, so nobody in a shared game has the better gun.
- **A change to the old accuracy made on the admin site counts as standing accuracy now.**

## 2026-12-24: The real sights are lined up, by code

Aiming could have been a zoom with the crosshair left on, or a clip for each gun. The guns are modelled after real ones with sights that work, so the gun is moved until the line over its two sights is the middle of the screen. That is computed from where the sights are, so it is exact for every gun, looking up or down and while turning, and a new gun needs only two points. The arms then reach for it as they do in a swing.

On a phone a tap turns it on and another off. A button to hold would have taken the thumb that looks around and fires.

## 2026-12-24: Windows are holes in the walls

In first person a picture of a window looks like one, and Mark chose that sight and bullets go through both ways. So the wall is cut round each window that is not boarded up, with a frame as deep as the wall and a see-through pane. Which windows are open follows from the place alone, so the game server cuts the same holes.

- **No breaking glass yet.** Panes would have to be kept by the game server and told to everyone. Until then a shot goes through and leaves the glass whole.
- **People, claws and blows are stopped by layers of their own** (`MapChunk.PANE_LAYER`), as a zombie at a window would otherwise hit a player who cannot reach the door in time.
- **Rooms are furnished within 28 m, not in every closed building.** Glass darkens with distance before that, as real glass does when it mirrors the sky, so empty rooms never show and phones are spared a street full of beds.

## 2026-12-24: Weapons are modelled from numbers, and fingers are posed by code

Mark asked for much more detail in the guns and hands once first person became the game, with models true to the real guns and in the colors of the painted pictures. Laying the painted picture on the side of a flat shape would have matched the colors exactly, but it has its light and outline painted in, and says nothing about the top and back, which is what the player sees. So each gun is built from measurements of its photo, and painted by code with the picture's colors and pixel size.

At the world's 33 pixels to a unit a pistol would be seven pixels long, so what is held, the hands and the forearms are seven times as fine. They are the only exception to the one pixel size.

The fingers could have been keys in every clip, but there are 60 clips and only a few ways to hold something. `HandPoses` keeps one pose for each and blends between them, so a new clip needs nothing for the fingers. Swapping whole hand meshes would have been simpler still, but hands would snap open and shut.

## 2026-12-24: Trees are grown from their seed, with leaves on flat cards

From eye level, the old crowns of a few big facets looked like umbrellas. A fixed set of finished tree models would have been the cheapest to place, but Mark wanted each to vary by its seed. So every tree grows its own trunk and branches, and only the clumps of leaves are ready-made. Copying a clump is one call per array, which keeps a tree at about 0.3 ms on a desktop. Solid leafy shapes instead of cards would be cheaper to draw but look like lumps again.

Drawing the leaves into the shadow map cost as much as drawing the rest of the woods, because every pixel there has to look up whether it is a hole. Plain shapes cast the shadow instead, and leaves receive none.

## 2026-12-24: A swing in first person follows a path of its own

The clip of the swing is made for a body seen from outside, and takes the weapon up behind the head. From the eyes it was off the screen for most of the wind-up and again at the end. A second clip in the player's model would have been the usual way, but its hand would still move with a chest that turns far round. So in first person `PlayerJoints` puts the hand on a path given from the eyes (`EyeSwing`) and bends the arm to reach it. Friends still see the clip.

## 2026-12-24: The driver sits inside the car's own model

A chase camera behind the car was the other way, and would have needed nothing new. But then getting in would leave first person, which is all the game is now. So the driver sees the car's own model from within. Its roof and pillars are already there, the glass is left out by the shader, and one small mesh adds the dashboard, wheel and seats. The cost is that pillars and the roof hide some of the road, as in a real car.

A thumb no longer points where the car should go on the map, because the view turns with the car. Up is ahead now.

## 2026-12-24: The game is first person only

Mark tried first person, which began as a joke, and asked to pivot completely to it. A setting for the view could have stayed, but then every new thing would have to look and play right in both, and the view from above rules out much that first person wants, such as things on ceilings and north walls. So the setting, the V key and the touch styles, which only matter from above, are gone from the screen.

The code for the view from above stays until Mark says to delete it. Most tests still use it, as they check what both views share.

## 2026-12-24: One line for every sidewalk, and slabs that never overlap

Mark saw sidewalks lying on top of each other at corners, with joints running diagonally. Each mapped path, made-up sidewalk and way to a crosswalk was a strip of its own, and strips were stretched round bends. Drawing the strips better would not have helped where the map itself has two paths, or one that cuts a corner through the street. So a mapped path beside a street now only says that there is a sidewalk on that side, and the sidewalk takes the same line as a made-up one. Paths elsewhere, as in parks, stay where the map has them. Crosswalks move up to a few meters to line up.

`SidewalkSlabs` then lays them one after another and cuts each new slab off at those already there. That also ends the flicker of layers that were a hair apart. The work is done when a tile is read, which takes about a tenth longer.

## 2026-12-24: One pixel size, and it is the player's

Mark wanted the ground and trees as fine as the models and furniture, and the same pixel size on people too. The ground had 13 pixels to a world unit, trees 21, roofs 18, fences 27, people and furniture 33, and cars and street objects 40.

Everything went to 33, because the player, most zombies and the furniture had it already. Going to 40 would have put a pixel of the ground close to one pixel of a small screen, where it can no longer be seen and starts to sparkle. Cars and street objects got slightly coarser, which made the download smaller even with the larger ground.

Finer textures sparkle more when the camera moves, so shaders blend the edges of pixels over one pixel of the screen, and read smaller copies of the textures far away.

## 2026-12-24: From above, luck decides on headshots

Mark wants a bullet that strikes the head to do more damage. From above, all shots fly level at about the height of a woman's head. Testing that line against the head would have made every close shot at a woman a headshot, and none at a crawler. Counting only how near a shot is to the middle would have made nearly every shot up close a headshot, as aiming is assisted. So shots are meant for each zombie's chest, and stray up and down by the gun's accuracy as they do sideways.

A gun with accuracy 10 therefore never hits the head from above. A miss over the head still counts as a body hit, or guns would have become weaker for a reason nobody can see.

## 2026-12-24: The map streams in by small steps, with a little more work in all

Mark saw large lag spikes when new map parts loaded. In the browser, one step could take over 200 ms, and the first drawing of a pool 400 ms. Threads would have been the other way, but the web build has none: turning them on needs special headers from the site and was not tried.

So everything is cut into steps of a few milliseconds. A chunk's navmesh is baked in four parts, which makes about a tenth more polygons, as one bake cannot be paused. All materials are drawn once at the start, which makes loading a little longer.

## 2026-12-24: Garages are never made-up buildings

Mark saw many garages standing apart from houses that could have held one, and asked for no made-up buildings: the garage is a room of the house, or a small building the map already has near a larger home.

On city blocks many of the real garages had been missed. Those of two-flats were left empty, as only houses had garages, and the bigger ones were laid out as tiny houses. Now flats count as homes too, and the map's own word for a garage comes before the guess from size and place. A small building at an alley is a garage even on a corner lot, where it stands closer to a street than its home does.

It costs few driveways, as nearly every house has room for a garage inside. A real coach house or a small cottage behind a bigger house now becomes a garage or a shed. The map cannot tell them apart, and a garage is the likelier.

## 2026-12-24: Departure Mono for all text

Replaced on 2026-12-25 by Jersey 25, see above.

Mark picked it from seven pixel fonts; the others were Pixelify Sans, Jersey 20, Jersey 10, VT323, DotGothic16 and Handjet. Its license, the SIL Open Font License, asks that the license goes along with it, so there is a copy beside each font file. Its edges are smoothed, because phones rarely draw our text at a whole multiple of 11 pixels, and without smoothing some strokes would come out thicker than others.

## 2026-12-23: Friends get in by a link and a name, four at most

Accounts were the alternative. They would let a player carry things to another device, but everyone would have to sign up before the first game. Claude picked the link and the limit of four, and Mark has not ruled on either. Four is one number (`GameServer.MAX_PLAYERS`), and accounts can still be put on top.

The link names one game, and each run is a new game. So the backend remembers which game a group went on to, and an old link leads there. An id for the group itself would have been the other way, but then every phone and server would have to keep two ids.

Someone who joins begins beside a friend, not where the run began, because the group may be far away by then.

## 2026-12-23: A thumb points where the car goes, and keys turn its wheel

The touch controls could have had a steering wheel and pedals. But the camera always looks north, so in a car that comes down the screen left and right would be swapped for the thumb, and it would take both thumbs all the time. Pointing works like walking. Keys cannot point as finely, so they are pedals and a wheel, as in most games with cars. Mark asked for driving with controls and has not ruled on which.

## 2026-12-23: The driver's phone moves the car

The server could have run the car from the pedals and sent back where it is. Then steering would answer a tenth of a second late, which at 20 m/s is two meters. So it goes as with walking: the phone moves it at once, and the server checks speed and walls. It only checks that the driver's body could go that way, not the whole car, because messages come 20 times a second and corners cut between two of them would throw honest drivers back.

A physics engine's vehicle with springs and tires was the other way to build it. The ground is flat and has no collider, and one body swept along it costs a phone almost nothing.

## 2026-12-23: First person shows the same world and the same body

Mark asked for a first-person mode for fun. It could have had its own arms and guns fixed to the camera, as most shooters do, but then every new weapon would need a second model and second animations. Instead the camera sits at the eyes of the usual model, whose arms are lifted into view. The cost is that swings, made to be seen from above, partly leave the screen.

Buildings get ceilings, but windows stay pictures on the wall, and a house is only furnished once the player is in it. Low plants still lean towards the north-facing camera, so from the side they look thin.

## 2026-12-23: The phone acts first with items too, and the server only answers when it disagrees

Asking the server before every move of an item, reload or swing would make each one wait for the connection. Phone and server have the same rules in the same order, so they come out the same, and only a refusal needs an answer: then everything the player has is sent, which is simple and cannot leave them half in step.

A game server that has just started takes the phone's word for what its player has. The alternative was to save it all in the backend. That comes with knowing who a player is, and until then a server that was restarted would have taken everyone's things.

## 2026-12-23: The shooter's phone says what was hit, and the server checks it

Phones show zombies a moment late. A server that worked out hits by itself would have to remember where every zombie was and rebuild what each player saw, and would still miss at times where the player saw a hit. Instead the phone says which zombie was hit and where, and the server refuses what cannot be. A cheater can aim perfectly, but cannot shoot through walls, faster than the gun, or harder.

A phone that loses the server stands still instead of playing on with zombies of its own, because two different streets full of zombies cannot be joined again. After 25 seconds it does take over, so that nobody loses a run to a bad connection or an update.

2026-12-25: for the first 5 seconds it now goes on, see "On a bad connection the phone goes on by itself".

## 2026-12-23: Windows are drawn on the wall, not cut into it

The camera looks down so steeply that through a real opening mostly the sill would show. A frame with a picture of the glass reads better, costs few triangles, and leaves the walls' seams alone. It also leaves seeing and shooting through windows for later: that changes how safe a house is, and glass that breaks has to be kept by the game server, so it is Mark's to decide.

2026-12-24: undone, see "Windows are holes in the walls".

## 2026-12-23: Paintings only hang where the camera sees them

The camera always looks north, so a painting on a wall that faces north would be drawn and never seen. They go on the other walls only. They are in the rugs' picture and mesh instead of a material of their own, which would have added a draw call for each floor.

## 2026-12-23: Melee weapons have a speed of their own

A swing's pace came from weight alone, and even a weightless weapon would have been only a tenth quicker than the hammer. Mark wanted the pocket knife fast. Making weight count for more would have changed the hammer and made heavy weapons unusable, so `speed` divides the times instead. It also divides the stagger and the energy: a knife that staggered as its weight says would have held a zombie still for good, and one that cost as much would have drained the bar in seconds.

## 2026-12-23: Apartment buildings are worked out, not picked from random tries

Flats shared the way offices are laid out: a few random sketches, and the best one kept. Homes came out in different widths, mirrored by chance, and upper floors had other homes than the ones below, so nothing repeated. Mark asked for rules that make a building look like apartments. Now `FlatPlan` cuts the outline into bars, keeps the ways to the doors and stairs free, and fills the rest with one standard home. Chance only picks between one and two bedrooms. Wings used to be ground floor only, which cut L and U shaped buildings short upstairs, so flats now build them on every floor.

Very small buildings gave mostly hallway that way, so they have one home on each floor, from the house rules.

## 2026-12-23: Interactions do not pause the game

The inventory and settings still pause, but a shared game cannot, so a new screen that did would have to be changed soon. Picking a lock with zombies about is also more exciting than in a frozen street. The player cannot fight meanwhile, so the panel closes with one tap and leaves the health bar, the minimap and the sides of the street in view.

A lock is picked by lifting pins to a line, as real ones are, and not by finding one secret angle, as in many games. It gives both thumbs a job, and difficulty comes from the number of pins and how exact one has to be.

## 2026-12-23: What counts as a city street

Benches and trash cans go on city streets, but the map does not say which those are. A street's class does not tell: a main road can run past fields, and a side street downtown is "minor" like one in a suburb. So `StreetFurniture` goes by the buildings: one that is no house close to the kerb, and at least one more nearby. That covers downtowns and small-town main streets, and leaves out houses and most shops behind a big car park.

## 2026-12-23: The time of day follows from the game's seed and age

The game server could have sent the time to everyone. But the backend already knows when a game was made, so its age is enough, and playing alone works the same way. It sends the age and not the time it was made, because phones' clocks can be minutes off. The hour a game starts at comes from its seed, because runs can be short, and if all began at sunrise most players would never see another light. A day takes 24 minutes, an hour two. Mark has not ruled on either.

The sun never goes lower than 20 degrees, or whole streets would lie in shadow, and it moves once a second, because turning it every frame makes the edges of shadows crawl.

Roads and sidewalks used to get only the light of the sky, so shadows stopped at the edge of the grass. Now the sun lights them too, and their colors are scaled to look about as before.

## 2026-12-23: The game server is this same Godot project, one process for each game

Zombies, paths, houses and combat already exist in GDScript. Rewriting the rules in Node would mean keeping two copies that agree exactly, and letting one player's phone run the game would end it whenever that phone locks. One process for each game means that a crash or a slow moment touches one group. Phones reach it by WebSocket, because browsers have no plain UDP and Cloudflare passes WebSockets through as set up now. The backend starts the processes, so the server needed no new services or ports.

The proposal was that phones send what the player wants to do, and the server moves them. Instead the phone moves its player and the server checks each move. Walking then feels the same as alone on any connection, and there is one way of moving instead of two that must agree. A cheater can at most move at full sprint, not through walls.

## 2026-12-23: Roofs are overlapping blocks, not one worked-out surface

The exact way to roof any outline is a "straight skeleton", which finds every ridge and valley. It is slow and fragile on real outlines, whose walls are never quite square, and it only makes hips. Instead an outline is cut into rectangles, each gets a simple roof, and they overlap. Whatever lies under another slope is hidden by it, so valleys come for free. It takes about a millisecond a building. The cost is some triangles nobody sees, and that a round building gets a blocky roof.

Roofs hide the rooms and furniture that had just been made visible in closed buildings, so chunks no longer draw that furniture. This gives phones back what it cost.

Gables that face north are hips instead. The camera looks north and never sees that side, but a gable there would hide players and make the camera tilt more.

## 2026-12-23: Backyards are made up, fences included

Mark had ruled out made-up fences, because they stood about at random. He then asked for backyards with fences, pools, patios and gardens, and the map has none of these. So fences are made up again, but only as part of a backyard: they join the house, leave a gate, and are shared by neighbors.

Yards are laid out by tile after driveways and garages, not with each chunk, for the same reasons as driveways. Near the edge of a tile there are none. Settling there which of two tiles' yards gives way would have taken more rules than the few missing yards are worth.

A pool could have been a real hole, but the ground is one flat mesh with paths and colliders on it. Its depth is painted by the shader instead, which looks right from the game's steep camera. The cost is that nothing can ever be in the water.

Reading a tile takes about a tenth longer, spread over many frames, and a chunk about a millisecond more to build.

## 2026-12-23: Each game keeps its own version of the map

Everyone in a game must have the same walls, but map data changes: Overture's part of a new area arrives half a minute after the first visitor, and tiles are renewed monthly. The server could have sent finished streets, which would mean building them there and sending far more. Instead it remembers, for each game, a hash of each part of every tile someone asked for, and serves parts by hash. A part is stored once for all games that use it, and since what is at a hash never changes, browsers keep it without asking again. The cost is that the first game in a new area goes without Overture's data to its end.

Phones no longer play on with half a tile. If a part does not arrive, they ask again.

## 2026-12-23: Small groups first, one world later

Mark chose this for multiplayer. Groups suit short runs that end in death, and one server can carry them. So a game has an id of its own and players are kept apart from it, to leave room for one lasting world.

## 2026-12-23: Closed buildings are dimmed by one see-through layer

*Replaced by "Closed buildings are no longer dimmed".*

They were filled with an opaque black solid, which is cheap to draw and hid everything. Mark wants to see rooms and furniture in there, dimly, and no zombies.

Each wall, floor and piece of furniture could have been darkened in its own shader instead. But the walls' inner and outer faces are one mesh, and anything new put in a house would have to know about it. A layer dims whatever is under it. There is never more than one over any spot, which keeps the dimness even and the cost to phones low.

*Since there are roofs, furniture of closed buildings is no longer drawn at all.* Furniture of closed buildings is now merged into each chunk's mesh, but only what can be seen: the top floor, and lower parts that do not go up. It casts no shadows. In a small town this drew up to 53,000 more triangles in a frame and at most eight more meshes. The building the player is in still has its own furniture meshes, which cast shadows and fade by floor.

## 2026-12-23: The camera tilts for fewer walls

The camera used to tilt for any wall that covered some of the player, doorways included. Mark found that disorienting, and asked for it only behind walls that run across the screen. Real walls stand at every angle, so the line is drawn at 45 degrees. The cost is that a wall just past that covers the player's legs, and the piece above a door covers a strip of them for a step.

Beside a tall building that is slightly turned, leaving out its side walls altogether would lose the player completely, so there the camera still tilts, only enough to show head and shoulders.

## 2026-12-23: Hospitals and clinics come from health registers, matched to buildings ahead of time

The map leaves most buildings in Chicago and Raleigh without a use, so Mark suggested lists of addresses from elsewhere. We use three public domain ones: Medicare's hospitals, the federal health centers, and the national provider register for other clinics. The well-known hospital list with coordinates, HIFLD, was taken offline in 2025.

An address is not a building: its point is often on the street or at the gate. The tool finds the building once and stores a point inside it, instead of the game searching for the nearest one during play. So the result can be read and checked, and is the same wherever a run starts. The lists are files in the repo, like the gun stats, and not rows in SQLite, so a change can be reviewed and undone.

The register names clinics by who is paid, so some names are a company's, and some clinics have closed.

## 2026-12-23: Clothes are meshes over a body, not other bodies

One model for each outfit would draw faster, but any mix of five slots can be worn, on two bodies and in many colors. So each garment is a mesh of its own over a body in underwear. The player is the only one dressed this way, so a few more meshes cost a phone little. A garment hidden by a jacket is not drawn.

## 2026-12-23: Rooms grew by drawing the whole map bigger

Replaced by "Places shrank to fit the people in them".

Mark wanted rooms 10% larger. Making only buildings bigger would push them over sidewalks, driveways and each other. Fitting fewer, larger rooms into the same outlines would cost small houses their dining rooms and bathrooms. So `WorldMap.SCALE` went from 2 to 2.2: every house keeps its layout and every room is 10% longer and wider. Streets and yards grow with them, so places are 10% farther apart. Furniture, trees, cars, doorways and wall heights are not measured in real meters and kept their size.

## 2026-12-23: Gear keeps its contents when taken off

Mark asked for room to come from what is worn, and left open what happens to things in gear that is taken off. The other options were to refuse taking off anything that is not empty, which makes changing a backpack a chore on a phone, or to spill the things, but nothing can lie on the ground yet. So each piece of gear holds its own things.

## 2026-12-23: One number sets the pace of a zombie's attack

A type could have had separate times for winding up, striking and recovering. Mark asked for one field for speed, so the three are fixed shares of it. A slower type then gives more warning as well as attacking less often, which is what makes its harder hit fair. The game deals damage at one moment of the strike and not where the drawn claws pass, as with the player's swing.

## 2026-12-23: A corpse is swapped for a zombie when it gets up

A body that can get up could have been a zombie all along, in a state of its own. Then everything that looks at zombies would have to leave it out: the minimap, aim assist, tapping, swings, gunshots. Forgetting one would tell the player which bodies are alive. So all bodies are the same plain `Corpse`, which also costs a phone almost nothing, and a zombie takes its place in the same pose the moment it stirs. The cost is that bodies on the ground cannot be hit.

They follow the run's seed, like furniture and unlike cars, so a street someone knows holds new surprises.

## 2026-12-23: Furniture follows the run's seed, and rooms follow the place

Mark asked for rooms to be decorated from the seed. Rooms and stairs still depend only on the place, so a street someone knows keeps its houses, but what stands in them is new every run. Seeding furniture by place too, as it was, made every run at one address look the same inside.

Each kind of furniture names the rooms it may stand in, instead of each room naming one fixed arrangement. So a new piece turns up in every fitting room with one line, and two rooms of a kind differ in more than where the couch is. What makes a room what it is (a bed, a stove) is never left to chance.

## 2026-12-23: Stats changed on the admin site live in the database

This partly replaces "Gun stats come from the backend, with a copy in the game" below. Mark wanted a website with sliders for balancing. It could have written to `guns.json` through a pull request, which keeps every change reviewed, but then each try takes a build and several minutes. So a change goes in SQLite and counts from the next run. The `.json` files still hold what everything starts out with, and the site can go back to it. What Git would have given, a history and a way to undo, the site has itself.

A stat that differs from its file is stored alone, not the whole weapon, so new stats and new numbers in the files still arrive with a build.

The site has no accounts of its own. Cloudflare Access already guards Mark's other sites, and a password of ours would be one more thing to get wrong. It listens on its own port, so that nothing on the game's public address can reach it.

## 2026-12-23: Driveways are made by tile, and depend on the place

Mark asked for driveways from the seed. That could have meant the run's seed, as for furniture, but driveways are part of the street, and he wants what is made up outdoors to stay put. So a house has the same one in every run.

They are worked out when a tile is read, like sidewalks, so that everything placed later keeps off them without knowing about them. Working them out with each chunk would have let them use the finished floor plan, and lead to the room that became a garage. But plans depend on doors and doors on roads, and trees in the next chunk would have to wait for it all. Instead the outline decides.

## 2026-12-23: The driveway decides where the garage goes, not the floor plan

Mark wanted every driveway to end at a garage. At first the plan of a house picked its rooms, so the room behind a driveway was only sometimes a garage. Planning every house when its tile is read, to know where the garage is, would take far too long. So it is the other way round: `DrivewayMaker` cuts the garage out of the outline with a few checks, and the plan later divides what is left.

*The next paragraph was replaced on 2026-12-24 by [garages are never made-up buildings](#2026-12-24-garages-are-never-made-up-buildings).*

Where the map shows no separate garage and the house has no room for one, a small building is made up behind the house or at the alley. Dropping those driveways instead would have left old, narrow streets with few. A house where nothing fits loses its driveway, because a garage without one looks odder than a house without either.

The cost is time: reading a tile takes about half as long again as with driveways alone, spread over many frames.

## 2026-12-23: Low plants are leaning pictures, and nothing bumps into them

A tuft or flower is one flat picture of two triangles. It leans back to face the camera, which always looks north and steeply down, so crossing two pictures as many games do would cost twice as much and show little more. If the camera ever turns, this has to change. All of a chunk's are one mesh.

Bushes could have blocked the way as trees do. That would mean colliders, holes in the navmesh and another thing to get stuck on with a thumb stick, for something that is only decoration.

## 2026-12-23: Blood is drawn by a shader, not by particle nodes

Godot's particle nodes would have needed one for each burst, and leaving spatter on the ground is work they do poorly in a browser. Moving each piece in a script is too slow on a phone. So the script writes a piece once, and the shader does the rest. All blood is one draw call, and nothing runs while no blood is about. The cost is that a piece cannot react to anything after it appears.

The first version threw angular drops that each left a round splat. Mark found it far too much, and the drops strange. Now the spray is pixels and thin streaks, and a hit leaves a single spatter made of many specks.

## 2026-12-23: The game reports the player's health and hunger, and the backend keeps them

Mark wanted health, energy, thirst and hunger tracked in the backend. The backend could have worked them out itself, but then every hit, sprint and swing would have to go through it, and the game would stop when the connection does. So the game changes them and reports them every five seconds. The cost is that a player who knows how could send false numbers, which matters only once players share a world.

There are no accounts, so a player is a random id kept in the browser. Another browser is another player. Accounts could later take over the same records.

## 2026-12-23: The camera tilts over walls instead of walls dropping

Inside a building, walls between the player and the camera used to sink almost to the floor. Mark did not like them going up and down, so walls now stay put and the camera swings towards overhead when one hides the player. It works outdoors behind buildings too, which the old way did not.

The tilt follows how close the wall is, rather than switching between two angles, so it starts gently on the way to a wall. It holds for a moment once the view clears, or a row of short walls would rock the camera. The cost is that a zombie close behind a wall can be hidden while the player stands further off.

## 2026-12-23: The minimap is textured by a shader, not from pictures

The map streams in and never ends, so it cannot be drawn ahead of time. Laying the game's own ground textures on it would not work either: one minimap pixel covers 2 m, so they turn to noise. Instead the map is drawn flat at one pixel per 2 m, and a shader gives each pixel its texture, outline and shadow by what is there and what is beside it. It moves in whole pixels, because edges would shimmer otherwise.

## 2026-12-23: Made-up sidewalks grow out from crosswalks

Many crosswalks led nowhere, because the map often lacks the sidewalks beside them. The simple fix, a sidewalk along both sides of every street, would pave lanes that have none in real life. So a sidewalk starts at a crosswalk and follows the street up to 130 real meters, or until it meets a mapped one. It bends towards the kerb past a wall that is too close, and stops where nothing fits. Streets without a crosswalk get none.

They are worked out for a whole map tile at once, so they do not depend on where the player is. The cost is that one stops at the edge of a tile, about every two kilometers.

## 2026-12-23: Made-up things are placed by map tile, not by meters from the start

Trees were seeded by meters from the starting place. They stayed put during a run, but the same street grew other trees when a run started at another address. `PlaceSeed` names places by their map tile instead. Moving the world's origin to a fixed point would also have worked, but far from it positions get too coarse to draw. Rounding can still tip about one tree in two thousand.

## 2026-12-23: A melee weapon's feel follows from its length and weight

Each weapon could have had its own wind-up time, reach, energy cost and stagger. Mark asked for length, weight and blunt or sharp, and everything else is worked out from those, so a new weapon behaves as it looks and there is little to tune. One that needs to break the pattern would need a stat of its own.

Later that day Mark asked for power as well, as guns have. It took over how hard zombies are pushed and thrown, which had followed from weight and damage type, and is the same number a gun would need to throw a body as far. Weight kept the swing's pace, its cost and the stagger.

A swing hits at one moment, everyone in front at once, rather than wherever the drawn weapon passes. That is the same on a slow phone as on a fast computer, and the zombie aimed at always counts first.

## 2026-12-23: Cars stand only on the street

Cars could also have been put in driveways, on lawns and against trees. Kept wholly on the street, they cannot shut a door, block a sidewalk or grow a tree through the roof, and none of those need to know about cars. The cost is that a crashed car has never hit anything you can see.

The models are painted in greys and tinted when a chunk is built, rather than made once for each color, so every car in a chunk is drawn at once from one texture.

## 2026-12-23: Furniture is drawn only in the building the player is in

*Replaced by "Closed buildings are dimmed by one see-through layer".*

Every closed building is filled with darkness, so nobody can see the furniture in it. Merging it into each chunk's mesh, as street objects are, would make phones handle a whole neighbourhood of beds and chairs for nothing. `Town` makes the mesh when the player walks in. Colliders and navmesh holes are still made with the chunk, because zombies walk in closed buildings too.

Couches are put together from an arm, a seat and a corner in three styles and tinted, instead of being modelled whole. That gives many lengths, shapes and colours from nine small meshes.

## 2026-12-23: Other buildings get their own layouts, in the same planner

Only houses had rooms, so downtown, where nearly every building is something else, looked empty. Real shops, offices and flats are not laid out like houses, so stretching the house rules over them gave odd results. They get two layouts of their own instead: rows of rooms along halls, or one big room with small ones behind it. Everything after the sketch (walls, doorways, stairs, wings) is shared with houses.

In very big buildings the rooms get bigger instead of more, to keep the game quick on phones.

## 2026-12-23: Folders are by subject, not by file type

Mark wants files grouped where they make sense together. Folders by type (`scripts/`, `shaders/`, `models/`) left 22 unrelated scripts in one folder and spread guns over three. By subject, everything about zombies is in one place, and a new subject gets a folder instead of adding to a pile. Generated files live with what uses them too, so a tool may write to several folders. The layout is in [folders.md](folders.md).

Tools stay in two places: those in `frontend/tools/` run inside Godot, which only sees files in its own project, and those in `tools/` do not need it.

## 2026-12-23: The body turns after the aim, not with it

Turning the player itself slowly would have smoothed the model, but made shots miss while it came round. Only the model turns over time, and shots stay exact. Steps for turning on the spot are worked out as it plays rather than made as clips, because a turn can be any size and can change halfway.

## 2026-12-23: Gun stats come from the backend, with a copy in the game

Mark wanted a gun object in the backend that serves stats to the game. They are in a file, `backend/guns.json`, not in SQLite: they are part of the game's design, so changes should be reviewed and undone like code, and the live database is not rebuilt by a new version. The game keeps a copy for playing without the backend and for tests, and a test fails when the two differ.

`power` (1 to 10) replaced `knockback` in meters a second, which nobody could judge by eye. Fire rate, reload time and hearing range stay in the game only, because Mark's list does not have them.

## 2026-12-22: Street objects stand at the kerb, not where they are mapped

The data marks lights, stop signs and crosswalks as points on the middle of the road, one for a junction or one for each way in. `StreetObjects` finds the junctions and puts one light at the kerb for each way in, facing the drivers. Hydrants, lamps and mailboxes near a street move into the grass beside it, because our sidewalks are moved too. An object with no room is left out. Traffic is taken to keep right everywhere, so in left-hand countries they stand on the wrong side.

Many real stop signs, street lights and hydrants are not in the data, and we do not fill them in.

## 2026-12-22: AI prepares gun pictures, code draws the pixels

Mark asked for a tool that mixes AI and code to turn real photos of guns into stylized pixel art. Asking an image model for finished pixel art often gives uneven pixels, stray colors and a different look each time, which is wrong for a set of many guns. So AI only cuts the gun out and, in some styles, repaints it more simply. Code then places every pixel from one fixed set of colors.

The models are open and run on our own machine. Paid services would be faster, but cost money for each picture and need a key, which must not be in this public repository.

## 2026-12-22: Tree density comes from the Forest Service's canopy map

Replaced on 2026-12-24 by data that is finer and counts both ways, see above.

The map tiles say where woods and parks are, but not how leafy a street is. The USFS NLCD Tree Canopy Cover map does, at 30 m, and is public domain. LANDFIRE's canopy cover reads 0 in towns, and Overture's land cover is too coarse. The cost is that it covers only the contiguous US.

Canopy only raises the base chances and never lowers them, because density felt low to begin with. A place that is bare, or has no data, still gets the base number of trees. Street trees feel it half as much, because a 30 m map misses many of them.

## 2026-12-22: Tap to shoot slides the picture, not the camera

Tap to shoot was removed on 2026-12-25, and the off-centre picture with it.

To draw the player on the right half, the camera could move aside instead. Then walking north would drift sideways on screen, and tree crowns and walls would hide different things. So the camera stays above the player and only the projection is off-centre. The cost is that tall things at the far left edge lean more.

Taps on the minimap still shoot in this style, because it covers ground close to the player. (Since 2026-12-23 the minimap is in the top left, far from the player. Taps on it still shoot, as anywhere outside the stick's corner.)

## 2026-12-22: No code graph for now

We tested two tools that let an agent look up how code connects, against plain text search, on questions about this game.

- **codebase-memory-mcp 0.13.0** was fast to set up and followed calls well when a function's name is used once. When two scripts share a name it guessed: it swapped who calls the player's and the zombie's `take_damage()`. It does not know variables such as `state` and `frozen`, constants or signals, and does not index scenes or shaders.
- **Serena 2.1.0** asks Godot itself, so it got nearly everything right, but credited the shot that hits a zombie to the player's `take_damage()`. It needs a Godot editor running beside every session, which took about 750 MB of memory.

Plain search found every use, at once, with nothing to install. Look at Serena again when searches return too much to read, or when changes start breaking things nobody knew were connected.

## 2026-12-22: House layouts are sketched, scored and picked

About three dozen layouts are drawn for each floor and the one closest to the rules is kept, because real outlines are too varied for one fixed recipe. The rules are data in `house_rules.gd`, apart from the code that applies them, so rooms can be added without touching it. A layout depends on the place and not on the run, so a house is the same on every visit.

## 2026-12-22: Written docs come before any code graph

Threads that work on the game start with no memory of it, and rules and reasons were only in chat. The repo now holds a guide, the design rules and this log, updated in the same pull request as each change. A code graph can show what connects to what, but not why, so any such tool comes on top of these docs.

## 2026-12-22: The server fetches builds; GitHub cannot reach it

Merging to `main` publishes a release, and the server checks for one every minute. The other way round, GitHub would need a login to the server. A bad build is rolled back by itself. Before this, builds were published by hand, and the live game could differ from `main`. See [`deploy/README.md`](../deploy/README.md).

## 2026-12-22: Characters are generated by a script

`tools/make_characters.gd` sculpts the models, paints their textures and makes the animations. Edit it and run it again; do not edit the `.glb` files, or the next run undoes it. It keeps every face flat and every pixel the same size, and changes can be reviewed as code.

## 2026-12-22: Hearing is separate from seeing, and set per gun

A gunshot sends zombies to where it was fired, rather than straight at the player, so noise has a cost but you can still slip away. The distance is `hearing_range` on each gun, so quiet and loud guns are possible.

## 2026-12-22: No made-up fences

Overture has few fences, so houses without one were first given a backyard fence and gate. Mark did not want random fences. The generated ones were removed, and most houses have none. (Since 2026-12-23, backyards have made-up fences. See above.)

## 2026-12-22: Houses get floors you can climb

The other option was taller buildings that only look taller, which is far less work. Mark asked for stairs to other floors, starting with houses. Heights and floor counts were already stored from Overture. Upper floors cover only the main block of a house, and are not visible from outside yet.

## 2026-12-23: Tall buildings stop at three floors outside too

Mark asked for buildings to show their full height from outside. Real heights were the other option, but the camera is only about 21 m up and floors are 3.6 m, so a five-floor building would reach into its view, and pulling the camera back would make everything smaller. Three is also as far as the player can climb, so a building looks the same outside as in. To follow Mark's rule that walls never move, the camera tilts further behind a tall building instead.

Replaced on 2026-12-25: towers have all their floors.

## 2026-12-22: SQLite, behind one file

Mark chose SQLite for now. Node has it built in, so the backend still needs no packages. All reads and writes go through `backend/store.js`, so moving to another database means changing that file only.

## 2026-12-22: OpenFreeMap is the base, Overture goes on top

OpenFreeMap serves small ready-made tiles, so any address loads quickly, and has roads, paths, water and parks. Overture adds building use, height, floors, fences, businesses and buildings OpenStreetMap lacks, but comes as huge files that the backend must cut up. The map still loads when Overture has nothing. Moving entirely to Overture would mean rebuilding what works for little gain.

Overture for the lower 48 states is roughly 29 GB, so areas are fetched when someone first goes there, apart from two states loaded ahead for testing.

## 2026-12-22: Pixel textures are generated and laid in world space

The ground shader picks each tile's turn from its place on the map, so a place looks the same on every visit. Sidewalks do not use it: laid in world space they looked like a grid over the map, so they have their own shader and a mesh that follows the path.

## 2026-12-22: No waves

Mark removed waves and their counters; they are not part of this game. Zombies now belong to places: each chunk gets its own as it is built. Upgrades were given after each wave, so they went too.

## 2026-12-22: Sidewalks are moved

OpenStreetMap often maps a sidewalk right against the houses, while our streets were drawn narrower than real ones. A path running along a street is moved to just past the kerb, with a strip of grass between. The drawn map therefore differs from the raw data on purpose.

## 2026-12-22: Real places are drawn at twice life size

Then 2.2 times, and now 1.4: see "Places shrank to fit the people in them".

At true scale the player looked far too big beside the buildings, and rooms were cramped. `WorldMap.SCALE` applies to everything from the map. Constants marked "real meters" are multiplied by it; "world units" are not.

## 2026-12-21: A backend that only serves map data

It keeps each tile after the first download, so OpenFreeMap is asked once for all players. The game still works without it by going to OpenFreeMap directly, but then has no marked entrances and no Overture data. Accounts, saves and multiplayer are not in it.

## 2026-12-21: The world is built in 64 m chunks around the player

An endless world cannot be built at once on a phone. Chunks are built, houses planned and tiles read a few milliseconds a frame. Everything of one kind in a chunk is merged into one mesh, so it takes few draw calls.

## 2026-12-21: Zombies find paths on a flat 2D navmesh

Each chunk bakes its own piece, with its edges snapped so that neighbours join exactly. Letting Godot search for near-miss edges took tens of milliseconds on every change.

Upper floors did not change this: each floor number has a flat map of its own, and `Town.find_path()` joins them at the stairs.

## 2026-12-21: One reused bullet trail, and effects warmed up at the start

Shooting stuttered. The browser was compiling the trail's shader on the first shot, and every shot built a new mesh. Any effect that first appears mid-game must be added to `WarmUp` in `main/main.tscn`.

2026-12-23: now a few reused trails, because each one flies and several can be in the air at once. The rest still holds.

2026-12-24: Trails move on a signal, `SceneTree.process_frame`, and so does the muzzle flash. Mark's screenshot of a browser game showed every trail hanging just off the barrel, where only a trail that never gets `_process()` would stay. What stops it was not found, and it was never reproduced. Switching `_process()` on and off for each shot is therefore not trusted here.

## 2026-12-21: GDScript, not C#

Mark chose it. It also keeps us on the standard version of Godot.
