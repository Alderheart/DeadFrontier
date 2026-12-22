# How houses are laid out

Every house gets rooms, and stairs if it has more than one floor. The rules come from how American houses are really planned: center-hall and side-hall colonials, ranches, foursquares and small cottages. The numbers live in [`scripts/map/house_rules.gd`](scripts/map/house_rules.gd), and `house_plan.gd` applies them. All sizes there are real meters; the game draws them twice as big.

## The rules

**Which buildings.** Buildings the map calls houses, plus buildings of unknown use with a footprint of 45 to 330 m². Shops, halls, sheds and separate garages stay one open room.

**Floors.** The map's floor count if it has one. Otherwise a measured height of 4.2 m or more means two floors, and 9 m or more means three. With neither, it is a guess: small footprints are more often two floors than big ones.

**The hall comes first.** It runs from the street side to the back, by the front door if it can, with rooms along both sides or one. Small one-floor houses may skip it, and then the front door opens into the living room. A side of the house wide enough for two rows of bedrooms gets its own hall between them.

**Stairs** run straight along one wall of the hall, with space to step off at both ends. Upper floors keep the same hall and stairs.

**What each floor has.** Every house has a living room, kitchen, bathroom and main bedroom. More rooms come with more space, in this order:

| Floor | Always | Then, as it gets bigger |
| --- | --- | --- |
| Only floor | living, kitchen, bath, main bedroom | bedroom, dining, bedroom, laundry, ensuite, office, bedroom, family, closet |
| Ground floor | living, kitchen | dining, bath, laundry, family, office, storage |
| Upstairs | main bedroom, bath | bedroom, bedroom, closet, ensuite, bedroom, office, bedroom |

**Where rooms go.** Living rooms and offices like the street side; kitchens, laundries and family rooms like the back. In a one-floor house, the bedrooms gather on one side of the hall. Upstairs bathrooms like to be over a kitchen, bathroom or laundry.

**Size and shape.** Each kind of room has a smallest, usual and biggest area and a narrowest side. A bedroom is 8 to 22 m² and at least 2.6 m wide, for example. Long thin rooms and rooms with no outside wall count against a layout.

**How rooms connect.** Each kind of room lists which rooms it may be entered from. Bedrooms open off the hall, an ensuite off a bedroom, a garage off the laundry or kitchen. Nobody has to walk through a bathroom, closet or garage. Living, dining, kitchen and family rooms join through wide openings, which also makes loops to run around.

**Odd outlines.** The biggest rectangle in the outline is the main block. What sticks out becomes a garage, sunroom, family room or office, on the ground floor only. Small bumps just widen the room beside them.

**The same every visit.** A house's layout depends only on where it stands and what the map says about it, not on the run. Starting from another place can tip a few houses (about 1 in 60) to another layout.

These are preferences, not laws. About three dozen layouts are drawn for each floor, scored against the rules, and the best one is kept.

## Changing them

- Sizes, colours, and which rooms open into which: `ROOMS`.
- Which rooms a house gets, and at what size: `PROGRAMS` and `FILLERS`.
- A new kind of room: add a line to `ROOMS`, then name it in `PROGRAMS`.
- Hall and stair sizes, and how floors are guessed: the constants with those names.

To see the result without playing, draw plans of real houses, from `frontend/`:

```
godot --headless --script res://tools/draw_houses.gd -- plans.svg 24
```

For anything placed in rooms later (furniture, loot), `world.plan_of(building)` gives each floor's rooms with their type and shape, and `room_at(spot, level)` says which room a spot is in.
