class_name FurnitureRules
## Which furniture goes in which kinds of room. Furniture reads this and lays the
## rooms out from the run's seed; change a number or add a line here to change
## every building. docs/houses.md explains it in plain words.
##
## Sizes are in the models' own units, as made by tools/make_furniture.gd.

## Every kind of furniture, in the order it is placed.
##
## rooms: the kinds of room it may stand in, as [chance, most, area]. A room gets
##     one if the chance allows, and another for each `area` it has, up to `most`.
##     Rooms always get what has a chance of 1, and that is placed first. The
##     rest follows in an order the seed picks.
## place: how it is laid out. "wall" stands it with its back to a wall. The others
##     are arrangements of several pieces, a function each in furniture.gd.
## kinds: for "wall", the models to pick from. pieces: [mesh, what tints it].
##     size: width and depth.
## corner: likes a corner better than the middle of a wall.
## biggest: tries its kinds from first to last, instead of any.
const ITEMS := {
	"dining table": { "place": "table", "rooms": { "dining": [1.0, 1] } },
	"couch and TV": { "place": "couch_and_tv", "rooms": { "living": [1.0, 1], "family": [1.0, 1] } },
	"bed": { "place": "bed", "rooms": { "main_bedroom": [1.0, 1], "bedroom": [1.0, 1] } },
	"kitchen counters": { "place": "counters", "rooms": { "kitchen": [1.0, 1] } },
	"desk": { "place": "desk", "rooms": { "office": [1.0, 4, 65.0], "bedroom": [0.25, 1], "main_bedroom": [0.15, 1] } },
	"shower": { "place": "wall", "corner": true, "rooms": { "bath": [1.0, 1], "ensuite": [1.0, 1] },
			"kinds": [{ "size": Vector2(1.0, 1.0), "pieces": [["Shower", ""]] }] },
	"toilet": { "place": "wall", "rooms": { "half_bath": [1.0, 1], "bath": [1.0, 1], "ensuite": [1.0, 1] },
			"kinds": [{ "size": Vector2(0.62, 0.74), "pieces": [["Toilet", ""]] }] },
	"bathroom sink": { "place": "wall", "biggest": true, "rooms": { "bath": [1.0, 1], "ensuite": [1.0, 1] },
			"kinds": [{ "size": Vector2(0.94, 0.52), "pieces": [["SinkCabinet", ""]] }, { "size": Vector2(0.62, 0.46), "pieces": [["SinkPedestal", ""]] }] },
	"half bath sink": { "place": "wall", "rooms": { "half_bath": [1.0, 1] },
			"kinds": [{ "size": Vector2(0.94, 0.52), "pieces": [["SinkCabinet", ""]] }, { "size": Vector2(0.62, 0.46), "pieces": [["SinkPedestal", ""]] }] },
	"kitchen island": { "place": "island", "rooms": { "kitchen": [0.8, 1] } },
	"kitchen table": { "place": "table", "rooms": { "kitchen": [0.6, 1] } },
	"bookshelf": { "place": "wall", "corner": true,
			"rooms": { "office": [0.95, 4, 13.0], "living": [0.65, 2, 40.0], "family": [0.5, 2, 40.0], "bedroom": [0.4, 1], "main_bedroom": [0.4, 2, 45.0] },
			"kinds": [{ "size": Vector2(1.0, 0.36), "pieces": [["Bookshelf", "wood"], ["BooksA", ""]] }, { "size": Vector2(1.0, 0.36), "pieces": [["Bookshelf", "wood"], ["BooksB", ""]] },
					{ "size": Vector2(1.2, 0.36), "pieces": [["BookshelfLow", "wood"], ["BooksLow", ""]] }] },
	"armchair": { "place": "armchair", "rooms": { "office": [0.35, 1], "living": [0.3, 1], "family": [0.3, 1], "main_bedroom": [0.35, 1] } },
	# Flat on the floor, so it takes no room and always goes in last.
	"rug": { "place": "rug", "flat": true, "rooms": { "living": [0.8, 1], "family": [0.6, 1], "main_bedroom": [0.8, 1], "bedroom": [0.6, 1] } },
}
## No more is added once this much of a room is taken.
const FULL := 0.34

## What cloth, wood, kitchen cabinets and worktops are tinted with.
const CLOTH := ["8c3b32", "3f5f7d", "56704a", "b08a4a", "6b4c70", "7d7468", "a9a397", "3d4650", "9c5a3c", "4f7a78", "c2b49a", "5a3d2e"]
const WOODS := ["ffffff", "d8b48c", "b58a68", "8a6a55", "f0d9b8"]
const CABINETS := ["ffffff", "ece3d0", "a3b39c", "7389a3", "c99c6c", "8a5f45", "68747e"]
const WORKTOPS := ["ffffff", "6d7074", "c9a27c", "b9b2a6"]

## Each rug's place in rugs.png, in pixels. They are as many meters as furniture is,
## so 40 pixels to a unit. tools/make_textures.gd draws them.
const RUGS := { "persian": Rect2(0, 0, 136, 92), "round": Rect2(0, 94, 96, 96), "striped": Rect2(0, 192, 112, 76) }
const RUG_PIXELS := 40.0

## [piece, length, width, chairs on each long side, chairs at the ends]
const TABLES := [["Table8", 3.0, 1.2, 3, 1], ["Table6", 2.2, 1.1, 2, 1], ["Table4", 1.5, 1.0, 1, 1], ["Table4", 1.5, 1.0, 1, 0]]
## [length, stools]
const ISLANDS := [[2.1, 3], [1.4, 2]]
## Each part of a row of kitchen counters: how wide it is, and its pieces.
const COUNTERS := {
	"fridge": [0.84, [["Fridge", ""]]],
	"sink": [0.7, [["CounterDoors", "cabinet"], ["WorktopSink", "worktop"], ["KitchenTap", ""]]],
	"stove": [0.7, [["Stove", ""], ["Hood", ""]]],
	"counter": [0.7, [["CounterDrawers", "cabinet"], ["Worktop", "worktop"]]],
	"cupboard": [0.7, [["CounterDoors", "cabinet"], ["Worktop", "worktop"], ["WallCabinet", "cabinet"]]],
	"microwave": [0.7, [["CounterDoors", "cabinet"], ["Worktop", "worktop"], ["Microwave", ""]]],
	"corner": [0.66, [["CounterCorner", "cabinet"], ["WorktopCorner", "worktop"]]],
}
const COUNTER_DEPTH := 0.66


## The furniture a kind of room may have, as [name, chance, most, area], in order.
static func items_for(room_type: String) -> Array:
	var found := []
	for item: String in ITEMS:
		var rule: Array = ITEMS[item].rooms.get(room_type, [])
		if not rule.is_empty():
			found.append([item, rule[0], rule[1], rule[2] if rule.size() > 2 else 0.0])
	return found


## True when this kind of room gets any furniture.
static func furnishes(room_type: String) -> bool:
	return ITEMS.values().any(func(item: Dictionary) -> bool: return item.rooms.has(room_type))
