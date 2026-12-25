# How buildings are laid out

Every house gets rooms, and stairs if it has more than one floor. The rules come from how American houses are really planned: center-hall and side-hall colonials, ranches, foursquares and small cottages. The numbers live in [`house_rules.gd`](../frontend/map/houses/house_rules.gd), and `house_plan.gd` applies them. All sizes there are real meters; the game draws them 1.4 times as big (`WorldMap.SCALE`).

## The rules

**Which buildings.** Buildings the map calls houses, plus buildings of unknown use with a footprint of 45 to 330 m². Others have layouts of their own, [below](#other-buildings). Sheds and separate garages stay one open space, as does any small building that belongs to a larger home beside it (`WorldMap.outbuildings`).

**Floors.** The map's floor count if it has one. Otherwise a measured height of 4.2 m or more means two floors, and 9 m or more means three, with one more for each 3 m above that. Other buildings have higher floors (`OTHER_` in `house_rules.gd`). There is no limit. With neither, it is a guess: small footprints are more often two floors than big ones.

**The hall comes first.** It runs from the street side to the back, by the front door if it can, with rooms along both sides or one. Small one-floor houses may skip it, and then the front door opens into the living room. A side of the house wide enough for two rows of bedrooms gets its own hall between them.

**Stairs** run straight along one wall of the hall, with space to step off at both ends. Upper floors keep the same hall and stairs. A house too small for the usual stairs gets shorter, steeper ones.

**What each floor has.** Every house has a living room, kitchen, bathroom and main bedroom. More rooms come with more space, in this order:

| Floor | Always | Then, as it gets bigger |
| --- | --- | --- |
| Only floor | living, kitchen, bath, main bedroom | bedroom, dining, bedroom, laundry, ensuite, half bath, office, bedroom, family, closet |
| Ground floor | living, kitchen | half bath, dining, laundry, family, office, storage |
| Upstairs | main bedroom, bath | bedroom, bedroom, closet, ensuite, bedroom, office, bedroom |

**No more than makes sense.** `LIMITS` says how many of each kind a whole house may have, all floors and wings together: one living room, family room, kitchen, dining room, office, laundry, sunroom and foyer, a main bedroom and up to five others, and so on. When a big house has everything, its rooms get bigger, and what is still left becomes storage. A third floor gets bedrooms, a bathroom and storage. All floors above it are laid out like the third, in every kind of building, and only their furniture differs.

**Foyer.** When the front door opens into the hall, the front end of the hall is a foyer, down to the foot of the stairs if there are any. A small wing with the front door in it can be one too. Layouts with a foyer are preferred, but small houses often still open into the living room. About four in ten houses have one.

**Bathrooms** come in two kinds. A half bath has a sink and a toilet, for floors where nobody sleeps and for shops, offices and schools. A full one (`bath`, or `ensuite` when it belongs to a bedroom) has a shower too.

**Where rooms go.** Living rooms and offices like the street side; kitchens, laundries and family rooms like the back. In a one-floor house, the bedrooms gather on one side of the hall. Upstairs bathrooms like to be over a kitchen, bathroom or laundry.

**Size and shape.** Each kind of room has a smallest, usual and biggest area and a narrowest side. A bedroom is 8 to 22 m² and at least 2.6 m wide, for example. Long thin rooms and rooms with no outside wall count against a layout.

**How rooms connect.** Each kind of room lists which rooms it may be entered from. Bedrooms open off the hall, an ensuite off a bedroom, a garage off the laundry or kitchen. Nobody has to walk through a bathroom, closet or garage. Living, dining, kitchen and family rooms join through wide openings, which also makes loops to run around.

**Odd outlines.** The biggest rectangle in the outline is the main block. What sticks out becomes a sunroom, family room or office, on the ground floor only. Small bumps just widen the room beside them.

**Garages** are not picked by the plan. A house has one only if a driveway leads there (see `garage_maker.gd`): a front corner of the house, about 5 to 6 m wide for two cars or 3 to 4 m for one, and at most 36% of it. It is cut off before the rest of the house is laid out, and gets a door to one of the rooms beside it. Nothing is built above it.

**The same every visit.** A house's layout depends only on where it stands and what the map says about it, not on the run. Its furniture does change from run to run. Starting from another place can tip a few houses (about 1 in 60) to another layout.

These are preferences, not laws. About three dozen layouts are drawn for each floor, scored against the rules, and the best one is kept.

## Other buildings

What the map calls a building decides its layout (`KIND_OF_USE` and `KIND_OF_CLASS`). A big building of unknown use has flats if it has more than one floor, and is a shop if not.

| Kind | Layout |
| --- | --- |
| Flats | A hallway with the same homes repeated along it, on every floor. They have rules of their own, in [apartments.md](apartments.md) |
| Offices, schools, hospitals, clinics | A hall from the front door to the back with the stairs in it, and halls off that, with offices and meeting rooms or classrooms, bathrooms and storage |
| Shops, warehouses, churches | One big room at the street. Storerooms, offices and a bathroom behind it, and the stairs in a back corner. Flats above small shops, offices above the others |

Wide buildings get more halls, about one every 15 m. Very big ones get bigger rooms instead of more. Wings that stick out get a hall of their own if they are big enough.

## Windows

Each room gets windows in its stretch of outer wall, spread evenly, by the rules in `ROOMS` in [`windows.gd`](../frontend/map/houses/windows.gd):

- Living, family and sun rooms get wide windows with three panes, or ordinary ones where the wall is short.
- Bedrooms, kitchens, dining rooms and offices get one or two ordinary ones on each outer wall, and a hall one.
- Bathrooms, laundries and stairs get a small one, high up. Closets, storage and garages get none.

They keep clear of corners, doorways and inner walls, and there is none where another building stands right outside. An upstairs window moves to be right above one below when it is close. Bookshelves, wall cabinets, stove hoods and paintings never cover one. A shower or fridge does only where it fits nowhere else.

Each has a look: bare glass, curtains, blinds, smashed or boarded up. All but the boarded ones are holes in the wall, on floors that have rooms.

Other buildings go by one look for the whole building (`windows`): plain, arched, stained glass or none, all alike whatever the room behind them, as on real ones. `window_sides` can leave them to the front alone. Offices, schools and churches have some by default, and so do the floors above shops (see "Decorations"). Stained glass goes in every room, in pointed windows, which are taller in a room with a high ceiling: one on each side of the front door, and a row along the other walls.

A building with a shop front has big shop windows side by side along its front, on the ground floor.

## Decorations

[`frontage.gd`](../frontend/map/houses/frontage.gd) draws what makes a building look like one on a main street: a frame and sign board round the shop windows, an awning or a flat canopy, and a cornice of brick or stone. The front is every wall in line with the front door. The ground between such a building and a street close by is paved up to the kerb (`WalkwayMaker`).

Each is a detail that can be picked for any building, like steeples and porches. Where nobody picked anything, [`decorations.gd`](../frontend/map/houses/decorations.gd) does, by the kind of building and its place: shop fronts for shops, windows and some steeples for churches, porches with columns for churches and public buildings, cornices for offices, schools and flats. How common each is stands at the top of that file. Warehouses get loading doors, offices and schools bands of stone or tan brick. Buildings in `backend/buildings.json` get only what is written there. `WorldMap.look_of()` gives the result.

[`wall_trim.gd`](../frontend/map/houses/wall_trim.gd) draws what plainer buildings have: bands and frames of stone round the windows, a strip of white metal along a flat roof, roll-up loading doors with bollards, steel doors under a lamp, and air conditioners on the roof. The doors are shut for good. Windows make way for them.

[`shelter.gd`](../frontend/map/houses/shelter.gd) puts a roof on posts, flat over a drive-through or a loading yard, or sloping for a picnic shelter.

[`grounds.gd`](../frontend/map/houses/grounds.gd) is about the lot around a building: asphalt with marked parking spaces and some cars, fences (one kind is black with a screen), and dumpsters, pallets, lamp posts, flagpoles, picnic tables, swings and climbing towers. By hand they stand exactly where `buildings.json` has them. Other buildings get some that suit their kind, from the `AROUND` table: dumpsters behind shops, a flag before schools and public buildings, playgrounds behind schools and flats.

[`house_trim.gd`](../frontend/map/houses/house_trim.gd) draws what houses and flats have: brick or stone chimneys, gutters with downspouts, shutters, iron fire escapes on the back of buildings with two to six floors, and air conditioners in some windows. They are only drawn, over people's heads or thin, so nobody bumps into them or climbs them.

## Deterioration

Every building is somewhere between looked after and in ruins. [`decay.gd`](../frontend/map/houses/decay.gd) gives it a wear from 0 to 3 by its place, the same in every run, and the detail `wear` picks one for a single building, also in the admin menu. How common each is stands at the top of the file (`COMMON`). Most are a little worn. The church where runs start is kept at `worn`.

- **On the surface**, from the shaders of walls and roofs: streaks of rain, dirt, moss, cracks, bricks that fell out, siding and paint that came off, and plaster inside that shows its laths. Roofs lose tiles, then boards, and those of ruins have holes with the rafters left.
- **Missing parts:** walls of damaged buildings and ruins have holes on the lowest three floors, with broken edges and rubble under them. A hole is a window with the look `hole`, so it is found by `WorldMap.windows_on()`. Bullets and sight go through, and people and zombies don't: the holes end above the floor.
- **What hangs on it:** more broken and boarded windows, shutters and gutters that hang loose or are gone, and chimneys without a top.

A new material or roof needs its own case in `wear_down()` in the wall shader or in the roof shader.

## Walls and floors

[`wall_finishes.gd`](../frontend/map/houses/wall_finishes.gd) picks siding, brick, stucco or concrete blocks for the outside of each building, by its kind and place, and one color of paint for the inside. [`room_floors.gd`](../frontend/map/houses/room_floors.gd) picks boards, tiles or carpet for each type of room. The color of each is the same all through a building.

Two walls must never have different faces in the same place, or they flicker as the player moves. Houses in a row share a wall, so `WallFinishes.finish()` leaves out what a neighbor covers. On a hill each house has its own floor, and a lower neighbor covers a wall only up to where its own walls end. `test_shared_walls` looks for such faces, and `test_hill_streets` does on a slope.

## Roofs

[`roof_maker.gd`](../frontend/map/houses/roof_maker.gd) makes the roof from the outline alone, and its opening comment gives the steps. Each wing is a block with a roof of its own, which runs into the main one. Where only the ground floor goes further out, that part gets a low roof against the wall above. The shape, tiles and color depend only on the place. The numbers to change are the constants at the top of the file.

## Furniture

[`furniture_rules.gd`](../frontend/map/houses/furniture_rules.gd) lists every kind of furniture with the room types it may stand in, how likely it is there and how many fit. `furniture.gd` lays each room out from the run's seed: first what such a room always has, then extras in an order the seed picks, until about a third of the floor is taken. The rooms themselves stay the same every run; only what is in them changes.

Rooms not named here stay empty for now.

- **Living room:** a TV stand against a wall and a couch facing it, against the wall across or out in the room when that is too far. Couches have two to four seats, in three styles and many colours. Some turn a corner or have an armchair beside them.
- **Dining room:** a table in the middle for as many people as fit, with chairs around it.
- **Bedroom:** a double bed in the middle of a wall with nightstands of two drawers, or a single bed in the corner of a small room.
- **Bathroom:** a toilet, a sink with a mirror (on a cabinet, or on a foot where space is tight), and in full ones a shower in a corner. Each has room to stand in front of it.

- **Office:** a desk of three drawers with a computer and an office chair, against a wall or looking out into the room, and usually bookshelves. Shops, offices and schools get the same, with more desks in big rooms.
- **Kitchen:** a row of counters with a fridge, a stove and a sink, along one wall, round a corner or on two walls. The parts of a row (`COUNTERS`) are all as high and as deep as each other, so any may stand beside any. Counters have three drawers, or a drawer over two doors, with cabinets on the wall above them, also across the corner. Nothing hangs in front of a window. Where there is room, a dishwasher goes beside the sink and a tall pantry cupboard at the end, past the fridge. Bigger kitchens get more counters, and most of those with room get an island with stools or a small table. An island is made of the same counters.
- **Garage, storage, stock room and some laundries:** metal racks with cartons, paint, tools and the like. A garage that stands apart has no plan, so `HousePlan.open_room()` makes one of a single room for its furniture. Racks keep clear of the cars and never cut off more of the floor than those already do.
- **Shop:** a sales counter with a register near the front door, rows of store shelves back to back with aisles to walk through, and more shelves and boxes along the walls. `AISLE_RACKS` keeps the biggest shops from having too many for a phone.
- **Stock room, storage:** store shelves with goods and stacks of cardboard boxes. Boxes also turn up in garages, closets, laundries and offices.
- **Hall of a warehouse:** blocks of racks and of wooden crates, back to back, spread over the whole hall with wide aisles. `WAREHOUSE_RACKS` keeps the biggest halls from having too many for a phone, so those have gaps.
- **Classroom, meeting room:** a desk, bookshelves and a filing cabinet, or a big table with chairs.
- **Church:** a wooden cross on the wall across from the front door, the pastor's stand before it, and rows of pews facing both, with an aisle down the middle and at the sides. The cross and the stand move along the wall when a doorway is in the middle. If the front door is on a side that leaves room for only a few rows, the pews may face another way. Rows are further apart than in a real church, so that people and zombies can walk between them. Some churches have cushions on the pews, and there are hymn books in the racks behind them.
- **Foyer:** a sitting bench and a rack of shoes, in the biggest size that leaves the doors and stairs free. A few have doors on every side and room for only one of them, or none.
- **Round tables:** some dining rooms and most small kitchen tables, with chairs or stools around them.
- **Coffee tables** stand in front of most couches.
- **Lamps:** a floor lamp in many living rooms, bedrooms and offices, and a small table with a lamp, at the end of the couch if there is room. They give no light.
- **Filing cabinets** in offices, classrooms and storage rooms, in five colors of metal like the store shelves (`METALS`).
- **Lockers** in some stock rooms, classrooms, storage rooms and meeting rooms, and **vending machines** with broken glass in meeting rooms, shops and stock rooms.
- **Workbenches** with a vise, two drawers and tools on the wall in garages, big stock rooms and some storage rooms, and **wooden crates** there and in some shops.
- **First-aid cabinets** hang on the wall in all kinds of workplaces and a few bathrooms, laundries and garages. Nothing stands under one, so that it can be reached. They have the white cross on green of safety signs, because the red cross is protected.
- **Dressers** with four drawers and **wardrobes** with clothes in bedrooms, and now and then in closets and storage rooms.
- **Washers and dryers** side by side in laundries where they fit, or a washer alone. Some stand in garages and bathrooms.
- **Safes** in some offices, stock rooms, shops and main bedrooms, and **trash cans** in most workplaces and kitchens.
- **Potted plants** in offices, meeting rooms, shops, churches, foyers, sun rooms and living rooms.
- **Vases** in eight colors, on the floor in most kinds of room, some with dry branches. Half of the dining tables have a small one with flowers.
- **Light switches:** a tiny flat picture on the wall beside a doorway, in nearly every room of every building except closets. Of a room's doorways, it takes one on a wall the camera sees if it can, and the way in rather than the door to a closet or bathroom. They do nothing.
- **Paintings:** a lake, flowers and a ship, flat pictures without a model. They only hang on walls that face the camera, which looks north, because the others are never seen. They keep off doorways and tall furniture, and rather take inner walls. They are in the same picture file as the rugs, so they cost no extra draw call.
- **Extras:** padded or wooden stools in most kinds of room, bookshelves in offices, bedrooms and living and family rooms, an armchair in some of these, and sometimes a desk in a bedroom.
- **Rugs:** three flat pictures, Persian, braided and round, or striped. They lie in most bedrooms and living and family rooms, in front of the couch, across the foot of a double bed or beside a single one. Nothing has to make way for them, and people walk over them.

**What opens.** Every drawer and door of the kitchen, bathroom cabinets, nightstands, desks, lockers, workbenches, vending machines, crates, first-aid cabinets, dressers, wardrobes, washing machines and safes is a piece of its own, made closed, over a hollow inside with shelves. `OPENS` in `furniture_rules.gd` says how each one moves, and `opened()` where it is then. They stand open once someone has searched them: see [looting.md](looting.md). The Models tab of the admin site shows them open. The things on a rack are a piece of their own too, so that it can be shown empty.

**What can be looted** is highlighted in yellow from up close. That is about 1 in 15, picked anew for each run, of everything in `OPENS` and in `LOOTABLE` in `furniture_rules.gd`. A new piece to loot needs its name there, and in `FURNITURE` in `loot_rules.gd` if it is not a drawer or door of another one.

All furniture is drawn 21% bigger than it was modelled, which is 10% twice. `SIZE` in `furniture.gd` changes all of it at once.

Doorways stay clear, and nothing is placed that would cut off a part of the room. If the best arrangement does not fit, smaller ones are tried. The arrangements are in `map/houses/furniture.gd`.

## Changing them

- Sizes, colours, and which rooms open into which: `ROOMS`.
- Which rooms a house gets, and at what size: `PROGRAMS` and `FILLERS`. The most of each: `LIMITS`.
- A new kind of room: add a line to `ROOMS`, then name it in `PROGRAMS`, or in `ROWS` for other buildings.
- A new kind of building: add a line to `KINDS`, and say what gets it in `KIND_OF_USE`.
- Which rooms a piece of furniture may stand in, how often, and its colours: `ITEMS` and the lists below it in `furniture_rules.gd`. A new piece that stands against a wall needs only its model and a line there. Something arranged in its own way also needs a `_place_` function in `furniture.gd`.
- Hall and stair sizes, and how floors are guessed: the constants with those names.

To see the result without playing, draw plans of real houses, from `frontend/`:

```
godot --headless --script res://tools/draw_houses.gd -- plans.svg 24
```

To see one kind only, add it at the end, as in `plans.svg 24 shop`.

For anything placed in rooms later (loot), `world.plan_of(building)` gives each floor's rooms with their type and shape, and `room_at(spot, level)` says which room a spot is in.
