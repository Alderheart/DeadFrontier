# How apartment buildings are laid out

Mark asked for rules that give buildings "that apartment effect". What gives it is repetition: one hallway, the same few homes over and over along it, and the same floor stacked on itself. The numbers live in [`flat_rules.gd`](../frontend/map/houses/flat_rules.gd), and `flat_plan.gd` applies them. Sizes are real meters, as in [houses.md](houses.md). The code calls them flats, because `apartments` is only one of the classes the map uses.

**Which buildings.** Those the map calls apartments, a hotel or a dormitory, however small. Also other residential buildings, and buildings of unknown use with more than one floor, when they are too big for a house.

## The building

1. **Hallways run lengthwise, with homes on both sides.** A building less than 10.6 m deep has homes on one side only. One deeper than 22.6 m has two hallways, with laundries and storage between them, because homes there would have no windows.
2. **Each part of an L, U, H or T shaped building has a hallway of its own**, joined to the next one's. A small part that links two bigger ones is all hallway. Smaller bumps only widen the rooms beside them.
3. **The front door leads to the hallway**, by an opening through the row of homes if need be. Buildings over 24 m long have hallways to their other doors too. In shorter ones those doors belong to a home.
4. **The stairs are as near the front door as goes.** They always run front to back. In a wide building they are in the opening from the front door, and in a deep one beside the hallway, with the laundry behind them.
5. **Every floor is the same**, wings included, so homes, walls and windows are right above each other. Only the laundry becomes storage upstairs.
6. **Small buildings, under 200 m², have one home on each floor** beside the stairs, like a Chicago two-flat. Its rooms follow the rules for a one-floor house.

## The homes

1. **A building has one standard home**, repeated exactly: 6.5 to 8.6 m of hallway with one bedroom, or in about a third of buildings 9.8 to 12.6 m with two. The width is picked so that as little as possible is left over.
2. **Each home is the mirror image of the one beside it**, so kitchens back on kitchens and bathrooms on bathrooms.
3. **What is left over goes to the homes at the ends**, which are often bigger, as corner homes are.
4. **One door each, onto the hallway**, into a small entry. The bath and the living room open off that.
5. **Rooms that need no window are by the hallway**: entry, bath, closet, kitchen. Living rooms and bedrooms are at the outside wall.
6. In rows less than 5.6 m deep the rooms stand in one line instead, and people come in by the living room.

At most about 16 homes fit on a floor before they get wider instead, to keep the game quick.

## Windows

Each room type has its own kind of window and spacing (`WINDOWS`): wide ones in living rooms, ordinary ones in bedrooms, small ones in bathrooms on an outside wall. They are spread evenly over each room's outside wall. So every copy of a home has the same windows, in line from floor to floor. One is left out only where a door is in the way. `HousePlan.windows` holds them.

## Looking at them

From `frontend/`, this draws big buildings of the saved map as if they were flats:

```
godot --headless --script res://tools/draw_houses.gd -- plans.svg 12 flats
```
