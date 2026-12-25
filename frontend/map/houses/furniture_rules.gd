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
## flat: a picture on the floor or a wall, which nothing has to make way for.
## place: how it is laid out. "wall" stands it with its back to a wall. The others
##     are arrangements of several pieces, a function each in furniture.gd.
## kinds: for "wall", the models to pick from. pieces: [mesh, what tints it].
##     size: width and depth.
## corner: likes a corner better than the middle of a wall.
## tall: would hide a window behind it. What a room always has still goes there when
##     nothing else fits; an extra is left out.
## biggest: tries its kinds from first to last, instead of any.
const ITEMS := {
	"dining table": { "place": "table", "rooms": { "dining": [1.0, 1] } },
	"couch and TV": { "place": "couch_and_tv", "rooms": { "living": [1.0, 1], "family": [1.0, 1] } },
	"bed": { "place": "bed", "rooms": { "main_bedroom": [1.0, 1], "bedroom": [1.0, 1] } },
	"kitchen counters": { "place": "counters", "rooms": { "kitchen": [1.0, 1] } },
	"desk": { "place": "desk", "rooms": { "office": [1.0, 4, 65.0], "classroom": [1.0, 1], "bedroom": [0.25, 1], "main_bedroom": [0.15, 1] } },
	# Along the aisles of a shop. The sales counter comes first, near the door.
	"sales counter": { "place": "sales_counter", "rooms": { "shop": [1.0, 1] } },
	"shop aisles": { "place": "aisles", "rooms": { "shop": [1.0, 1] } },
	# In the hall of a warehouse, but not in the storeroom of a shop.
	"warehouse rows": { "place": "warehouse_rows", "rooms": { "stock": [1.0, 1] } },
	"store shelf": { "place": "wall", "rooms": { "stock": [0.95, 6, 9.0], "shop": [0.9, 6, 22.0], "classroom": [0.3, 1] },
			"tall": true, "kinds": [{ "size": Vector2(1.2, 0.42), "pieces": [["StoreShelf", "metal"], ["GoodsA", ""]] }, { "size": Vector2(1.2, 0.42), "pieces": [["StoreShelf", "metal"], ["GoodsB", ""]] },
					{ "size": Vector2(1.2, 0.42), "pieces": [["StoreShelf", "metal"], ["GoodsC", ""]] }] },
	"boxes": { "place": "wall", "corner": true, "rooms": { "garage": [0.6, 2, 18.0], "stock": [0.9, 5, 14.0], "storage": [0.8, 3, 9.0], "shop": [0.5, 2, 60.0], "office": [0.2, 1], "closet": [0.3, 1], "laundry": [0.25, 1] },
			"kinds": [{ "size": Vector2(0.92, 0.48), "pieces": [["BoxesBig", ""]] }, { "size": Vector2(0.6, 0.48), "pieces": [["BoxesSmall", ""]] }] },
	"meeting table": { "place": "table", "rooms": { "meeting": [1.0, 1] } },
	"pews": { "place": "pews", "rooms": { "assembly": [1.0, 1] } },
	"bench": { "place": "wall", "biggest": true, "rooms": { "foyer": [1.0, 1] }, "kinds": [
			{ "size": Vector2(1.15, 0.38), "pieces": [["BenchLong", "wood"], ["BenchPadLong", "cloth"]] },
			{ "size": Vector2(0.85, 0.38), "pieces": [["BenchShort", "wood"], ["BenchPadShort", "cloth"]] },
			{ "size": Vector2(0.6, 0.38), "pieces": [["BenchNarrow", "wood"], ["BenchPadNarrow", "cloth"]] }] },
	"shoe rack": { "place": "wall", "biggest": true, "rooms": { "foyer": [0.95, 1] }, "kinds": [
			{ "size": Vector2(0.95, 0.32), "pieces": [["ShoeRackLong", "wood"], ["ShoesLong", ""]] },
			{ "size": Vector2(0.65, 0.32), "pieces": [["ShoeRackShort", "wood"], ["ShoesShort", ""]] },
			{ "size": Vector2(0.42, 0.32), "pieces": [["ShoeRackNarrow", "wood"], ["ShoesNarrow", ""]] }] },
	"shower": { "place": "wall", "corner": true, "tall": true, "rooms": { "bath": [1.0, 1], "ensuite": [1.0, 1] },
			"kinds": [{ "size": Vector2(1.0, 1.0), "pieces": [["Shower", ""]] }] },
	"toilet": { "place": "wall", "rooms": { "half_bath": [1.0, 1], "bath": [1.0, 1], "ensuite": [1.0, 1] },
			"kinds": [{ "size": Vector2(0.62, 0.74), "pieces": [["Toilet", ""]] }] },
	"bathroom sink": { "place": "wall", "biggest": true, "rooms": { "bath": [1.0, 1], "ensuite": [1.0, 1] },
			"kinds": [{ "size": Vector2(0.94, 0.52), "pieces": [["SinkCabinet", ""], ["SinkDoorLeft", ""], ["SinkDoorRight", ""]] }, { "size": Vector2(0.62, 0.46), "pieces": [["SinkPedestal", ""]] }] },
	"half bath sink": { "place": "wall", "rooms": { "half_bath": [1.0, 1] },
			"kinds": [{ "size": Vector2(0.94, 0.52), "pieces": [["SinkCabinet", ""], ["SinkDoorLeft", ""], ["SinkDoorRight", ""]] }, { "size": Vector2(0.62, 0.46), "pieces": [["SinkPedestal", ""]] }] },
	"kitchen island": { "place": "island", "rooms": { "kitchen": [0.8, 1] } },
	"kitchen table": { "place": "table", "rooms": { "kitchen": [0.6, 1] } },
	"coffee table": { "place": "coffee_table", "rooms": { "living": [0.8, 1], "family": [0.7, 1] } },
	"stool": { "place": "wall", "corner": true, "rooms": { "main_bedroom": [0.35, 1], "bedroom": [0.3, 1], "living": [0.25, 1], "family": [0.25, 1], "office": [0.2, 1], "foyer": [0.25, 1] },
			"kinds": [{ "size": Vector2(0.52, 0.52), "pieces": [["StoolLegs", "wood"], ["StoolPad", "cloth"]] }, { "size": Vector2(0.42, 0.42), "pieces": [["StoolWood", "wood"]] }] },
	"lamp table": { "place": "lamp_table", "rooms": { "living": [0.6, 1], "family": [0.5, 1], "foyer": [0.3, 1], "office": [0.25, 1] },
			"kinds": [{ "size": Vector2(0.5, 0.5), "pieces": [["LampTable", "wood"], ["TableLampFoot", "vase"], ["TableLamp", ""]] }] },
	"floor lamp": { "place": "wall", "corner": true, "rooms": { "living": [0.5, 1], "family": [0.45, 1], "main_bedroom": [0.35, 1], "bedroom": [0.25, 1], "office": [0.45, 1] },
			"kinds": [{ "size": Vector2(0.44, 0.44), "pieces": [["FloorLamp", ""]] }] },
	"vase": { "place": "wall", "corner": true, "rooms": { "foyer": [0.4, 1], "living": [0.4, 1], "family": [0.3, 1], "dining": [0.45, 1], "main_bedroom": [0.25, 1], "office": [0.2, 1] },
			"kinds": [{ "size": Vector2(0.4, 0.4), "pieces": [["VaseFloor", "vase"], ["VaseBranches", ""]] }, { "size": Vector2(0.36, 0.36), "pieces": [["VaseFloor", "vase"]] }] },
	"bookshelf": { "place": "wall", "corner": true, "tall": true,
			"rooms": { "office": [0.95, 4, 13.0], "classroom": [0.8, 2, 30.0], "meeting": [0.4, 1], "living": [0.65, 2, 40.0], "family": [0.5, 2, 40.0], "bedroom": [0.4, 1], "main_bedroom": [0.4, 2, 45.0] },
			"kinds": [{ "size": Vector2(1.0, 0.36), "pieces": [["Bookshelf", "wood"], ["BooksA", ""]] }, { "size": Vector2(1.0, 0.36), "pieces": [["Bookshelf", "wood"], ["BooksB", ""]] },
					{ "size": Vector2(1.2, 0.36), "pieces": [["BookshelfLow", "wood"], ["BooksLow", ""]] }] },
	"filing cabinet": { "place": "wall", "corner": true, "rooms": { "office": [0.7, 2, 12.0], "classroom": [0.4, 1], "meeting": [0.25, 1], "storage": [0.3, 1] },
			"kinds": [{ "size": Vector2(0.48, 0.6), "pieces": [["FilingCabinet", "metal"]] }] },
	"potted plant": { "place": "wall", "corner": true, "rooms": { "office": [0.4, 1], "meeting": [0.7, 2, 30.0], "foyer": [0.3, 1], "living": [0.4, 1], "family": [0.3, 1], "dining": [0.3, 1],
			"main_bedroom": [0.2, 1], "sunroom": [0.9, 3, 7.0], "shop": [0.4, 1], "classroom": [0.5, 1], "assembly": [0.7, 2, 60.0] },
			"kinds": [{ "size": Vector2(0.5, 0.5), "pieces": [["PlantPot", "vase"], ["PlantLeaves", ""]] }] },
	"armchair": { "place": "armchair", "rooms": { "office": [0.35, 1], "living": [0.3, 1], "family": [0.3, 1], "main_bedroom": [0.35, 1] } },
	"metal rack": { "place": "wall", "tall": true,
			"rooms": { "garage": [0.95, 3, 14.0], "storage": [0.8, 2, 9.0], "stock": [0.8, 4, 16.0], "laundry": [0.4, 1] }, "kinds": [
			{ "size": Vector2(1.34, 0.47), "pieces": [["RackLong", ""], ["RackThingsA", ""]] },
			{ "size": Vector2(1.34, 0.47), "pieces": [["RackLong", ""], ["RackThingsB", ""]] },
			{ "size": Vector2(0.89, 0.47), "pieces": [["RackShort", ""], ["RackThingsShort", ""]] }] },
	"lockers": { "place": "wall", "tall": true, "rooms": { "stock": [0.6, 2, 60.0], "classroom": [0.4, 1], "storage": [0.3, 1], "meeting": [0.2, 1], "garage": [0.12, 1] },
			"kinds": [{ "size": Vector2(1.1, 0.46), "pieces": [["Lockers", "metal"], ["LockerDoor1", "metal"], ["LockerDoor2", "metal"], ["LockerDoor3", "metal"]] }] },
	"workbench": { "place": "wall", "tall": true, "rooms": { "garage": [0.6, 1], "stock": [0.5, 2, 90.0], "storage": [0.25, 1] },
			"kinds": [{ "size": Vector2(1.6, 0.68), "pieces": [["Workbench", ""], ["WorkbenchDrawer1", ""], ["WorkbenchDrawer2", ""], ["WorkbenchThings", ""]] }] },
	"vending machine": { "place": "wall", "tall": true, "rooms": { "meeting": [0.35, 1], "shop": [0.35, 1], "stock": [0.2, 1] },
			"kinds": [{ "size": Vector2(0.96, 0.76), "pieces": [["VendingMachine", "cloth"], ["VendingDoor", "cloth"], ["VendingSnacks", ""]] }] },
	"wooden crate": { "place": "wall", "corner": true, "rooms": { "stock": [0.9, 8, 14.0], "storage": [0.5, 2, 12.0], "garage": [0.35, 1], "shop": [0.2, 1] },
			"kinds": [{ "size": Vector2(1.06, 0.74), "pieces": [["Crate", ""], ["CrateLid", ""], ["CrateStraw", ""]] }] },
	# It hangs on the wall, but nothing stands under it, so that it can be reached.
	"first-aid cabinet": { "place": "wall", "tall": true, "rooms": { "stock": [0.7, 1], "classroom": [0.5, 1], "office": [0.2, 1], "meeting": [0.25, 1], "shop": [0.35, 1], "garage": [0.3, 1], "laundry": [0.2, 1], "bath": [0.25, 1], "half_bath": [0.2, 1] },
			"kinds": [{ "size": Vector2(0.48, 0.18), "pieces": [["FirstAidCabinet", ""], ["FirstAidDoor", ""]] }] },
	"dresser": { "place": "wall", "rooms": { "main_bedroom": [0.85, 1], "bedroom": [0.6, 1], "closet": [0.3, 1], "storage": [0.12, 1] },
			"kinds": [{ "size": Vector2(1.18, 0.5), "pieces": [["Dresser", "wood"], ["DresserDrawer1", "wood"], ["DresserDrawer2", "wood"], ["DresserDrawer3", "wood"], ["DresserDrawer4", "wood"], ["DresserThings", ""]] },
					{ "size": Vector2(1.18, 0.5), "pieces": [["Dresser", "wood"], ["DresserDrawer1", "wood"], ["DresserDrawer2", "wood"], ["DresserDrawer3", "wood"], ["DresserDrawer4", "wood"]] }] },
	"wardrobe": { "place": "wall", "corner": true, "tall": true, "rooms": { "main_bedroom": [0.6, 1], "bedroom": [0.5, 1], "closet": [0.35, 1], "foyer": [0.15, 1], "storage": [0.15, 1] },
			"kinds": [{ "size": Vector2(1.2, 0.62), "pieces": [["Wardrobe", "wood"], ["WardrobeDoorLeft", "wood"], ["WardrobeDoorRight", "wood"], ["WardrobeClothes", ""]] }] },
	"washer": { "place": "wall", "biggest": true, "rooms": { "laundry": [1.0, 1], "bath": [0.1, 1], "garage": [0.12, 1] }, "kinds": [
			{ "size": Vector2(1.4, 0.7), "pieces": [["WasherDryer", ""], ["WasherDoorLeft", ""], ["WasherDoorRight", ""]] },
			{ "size": Vector2(0.7, 0.7), "pieces": [["Washer", ""], ["WasherDoor", ""]] }] },
	"safe": { "place": "wall", "corner": true, "rooms": { "office": [0.3, 1], "stock": [0.25, 1], "main_bedroom": [0.15, 1], "storage": [0.12, 1], "shop": [0.12, 1] },
			"kinds": [{ "size": Vector2(0.62, 0.58), "pieces": [["Safe", ""], ["SafeDoor", ""]] }] },
	"trash can": { "place": "wall", "corner": true, "rooms": { "office": [0.6, 1], "kitchen": [0.6, 1], "classroom": [0.8, 1], "meeting": [0.6, 1], "shop": [0.6, 1], "bath": [0.35, 1], "half_bath": [0.3, 1], "laundry": [0.4, 1], "stock": [0.4, 1], "garage": [0.35, 1], "assembly": [0.4, 1] },
			"kinds": [{ "size": Vector2(0.4, 0.4), "pieces": [["TrashCan", "metal"], ["TrashThings", ""]] }] },
	# Flat, so they take no room and always go in last.
	"painting": { "place": "painting", "flat": true, "rooms": { "living": [0.85, 2, 30.0], "family": [0.7, 2, 30.0], "dining": [0.75, 1], "main_bedroom": [0.6, 1],
			"bedroom": [0.45, 1], "office": [0.6, 1], "foyer": [0.6, 1] } },
	"rug": { "place": "rug", "flat": true, "rooms": { "living": [0.8, 1], "family": [0.6, 1], "main_bedroom": [0.8, 1], "bedroom": [0.6, 1] } },
}
## No more is added once this much of a room is taken.
const FULL := 0.34

## What cloth, wood, kitchen cabinets and worktops are tinted with.
const CLOTH := ["8c3b32", "3f5f7d", "56704a", "b08a4a", "6b4c70", "7d7468", "a9a397", "3d4650", "9c5a3c", "4f7a78", "c2b49a", "5a3d2e"]
const WOODS := ["ffffff", "d8b48c", "b58a68", "8a6a55", "f0d9b8"]
const CABINETS := ["ffffff", "ece3d0", "a3b39c", "7389a3", "c99c6c", "8a5f45", "68747e"]
const METALS := ["ffffff", "c9c2ae", "8f9aa3", "7c8f7a", "5f666d"]
const WORKTOPS := ["ffffff", "6d7074", "c9a27c", "b9b2a6"]
## Vases and the feet of table lamps. Each gets one of its own.
const VASES := ["f2efe6", "2f5f8f", "3f8a86", "b5533c", "d9a441", "4f7a4a", "7a3f5e", "3a3f46"]
## How many dining tables have a vase of flowers in the middle.
const FLOWERS := 0.5

## Each rug's place in rugs.png, in pixels. They are as many meters as furniture is,
## so 40 pixels to a unit. tools/make_textures.gd draws them.
const RUGS := { "persian": Rect2(0, 0, 136, 92), "round": Rect2(0, 94, 96, 96), "striped": Rect2(0, 192, 112, 76) }
const RUG_PIXELS := 40.0
## The paintings, in the same picture and at the same scale, frames included.
const PAINTINGS := { "lake": Rect2(0, 270, 56, 42), "flowers": Rect2(58, 270, 34, 46), "ship": Rect2(94, 270, 42, 38) }
## How high the middle of a painting hangs, and the furniture that reaches so high
## that none may hang behind it.
const PAINTING_HEIGHT := 1.72
const TALL := ["Bookshelf", "BookshelfLow", "StoreShelf", "FilingCabinet", "PlantLeaves", "TvBig", "TvSmall", "Nightstand", "Computer", "FloorLamp", "TableLamp", "VaseBranches", "RackLong", "RackShort", "Lockers", "Workbench", "VendingMachine", "FirstAidCabinet", "Wardrobe"]
## A light switch, in the same picture, and how high it is.
const SWITCH := Rect2(100, 96, 6, 8)
const SWITCH_HEIGHT := 1.15
## Rooms without one, and what else would hide one.
const NO_SWITCH := ["stairs", "closet"]
const HIDES_SWITCH := ["Wardrobe", "Lockers", "Workbench", "VendingMachine", "FirstAidCabinet", "Fridge", "Shower", "WallCabinet", "Hood", "Microwave", "BedDouble", "Pantry", "WallCabinetCorner"]

## [piece, length, width, chairs on each long side, chairs at the ends]
const TABLES := [["Table8", 3.0, 1.2, 3, 1], ["Table6", 2.2, 1.1, 2, 1], ["Table4", 1.5, 1.0, 1, 1], ["Table4", 1.5, 1.0, 1, 0], ["Table4", 1.5, 1.0, 0, 1]]
const ROUND_TABLE := ["TableRound", 1.2, 1.2, 1, 1]
## How many of the tables are round, by room, and how many of those have stools
## around them instead of chairs.
const ROUND := { "dining": 0.3, "kitchen": 0.55, "meeting": 0.15 }
const ROUND_WITH_STOOLS := 0.5
## The most racks in one stretch of a shop's aisles, on each side of it.
const AISLE_LONGEST := 6
## The most racks there are in the aisles of one shop, to keep the biggest ones quick.
const AISLE_RACKS := 64
## The same for the hall of a warehouse, the smallest that gets rows, and how much of them
## is crates instead.
const WAREHOUSE_RACKS := 72
const WAREHOUSE_AREA := 110.0
const WAREHOUSE_CRATES := 0.4
## The most stretches in one pew, rows, and blocks of pews side by side. The biggest halls
## keep open floor at the back.
const PEW_LONGEST := 4
const PEW_ROWS := 14
const PEW_BLOCKS := 4
## What pews, the lectern and the cross are tinted with. The darker woods turn a room full
## of them black.
const PEW_WOODS := ["ffffff", "d8b48c", "f0d9b8"]
## How many churches have cushions on their pews, and how many stretches have hymn books.
const PEW_CUSHIONS := 0.6
const PEW_BOOKS := 0.6
## [length, stools]
const ISLANDS := [[2.1, 3], [1.4, 2]]
## The drawers and doors of each thing that opens, as their pieces stand in the same spot.
const THREE_DRAWERS := [["CounterDrawer1", "cabinet"], ["CounterDrawer2", "cabinet"], ["CounterDrawer3", "cabinet"]]
const COUNTER_DOORS := [["CounterDoorLeft", "cabinet"], ["CounterDoorRight", "cabinet"]]
const WALL_CABINET := [["WallCabinet", "cabinet"], ["WallDoorLeft", "cabinet"], ["WallDoorRight", "cabinet"]]
const NIGHTSTAND_DRAWERS := ["NightstandDrawer1", "NightstandDrawer2"]
const DESK_DRAWERS := ["DeskDrawer1", "DeskDrawer2", "DeskDrawer3"]
## Each part of a row of kitchen counters: how wide it is, and its pieces. All are as high
## and as deep as each other, so that any may stand beside any.
const COUNTERS := {
	"fridge": [0.84, [["Fridge", ""], ["FridgeDoor", ""], ["FreezerDoor", ""]]],
	"sink": [0.7, [["CounterSink", "cabinet"], ["WorktopSink", "worktop"], ["KitchenTap", ""]] + COUNTER_DOORS],
	"stove": [0.7, [["Stove", ""], ["OvenDoor", ""], ["StoveDrawer", ""], ["Hood", ""]]],
	"dishwasher": [0.7, [["Dishwasher", ""], ["DishwasherDoor", ""], ["Worktop", "worktop"]] + WALL_CABINET],
	"drawers": [0.7, [["CounterCase", "cabinet"], ["Worktop", "worktop"]] + THREE_DRAWERS + WALL_CABINET],
	"cupboard": [0.7, [["CounterCase", "cabinet"], ["Worktop", "worktop"], ["CounterDrawer3", "cabinet"]] + COUNTER_DOORS + WALL_CABINET],
	"microwave": [0.7, [["CounterCase", "cabinet"], ["Worktop", "worktop"], ["CounterDrawer3", "cabinet"], ["Microwave", ""]] + COUNTER_DOORS],
	"pantry": [0.7, [["Pantry", "cabinet"], ["PantryDoorLeft", "cabinet"], ["PantryDoorRight", "cabinet"], ["PantryTopLeft", "cabinet"], ["PantryTopRight", "cabinet"]]],
	"corner": [0.66, [["CounterCorner", "cabinet"], ["WorktopCorner", "worktop"], ["WallCabinetCorner", "cabinet"], ["WallCornerDoor", "cabinet"]]],
}
## What stands under the top of an island, from one end to the other.
const UNDER_ISLAND := { "drawers": THREE_DRAWERS, "cupboard": [["CounterDrawer3", "cabinet"], ["CounterDoorLeft", "cabinet"], ["CounterDoorRight", "cabinet"]] }
## How many kitchens have a dishwasher, and a pantry cupboard, when there is room.
const DISHWASHER := 0.95
const PANTRY := 0.5
const COUNTER_DEPTH := 0.66
## What hangs on the wall over the counters, and is left out at a window.
const HANGING := ["WallCabinet", "WallDoorLeft", "WallDoorRight", "WallCabinetCorner", "WallCornerDoor", "Hood"]
## The parts of a row that reach up to the wall cabinets, and would hide a window.
const TALL_PARTS := ["fridge", "pantry"]

## How each drawer and door opens, in the models' own units. They are made closed, as pieces
## of their own, so that whatever is searched can be shown open: opened() gives the way
## there.
##   "slide": how far it comes out. "swing": round an upright hinge at (x, z), and how far.
##   "drop": round a level hinge at (y, z) below it, and how far. A lid that lifts has its
##     hinge behind it and a turn below 0.
const OPENS := {
	"CounterDrawer1": ["slide", 0.42], "CounterDrawer2": ["slide", 0.42], "CounterDrawer3": ["slide", 0.42],
	"CounterDoorLeft": ["swing", Vector2(-0.335, -0.29), 100.0], "CounterDoorRight": ["swing", Vector2(0.335, -0.29), -100.0],
	"WallDoorLeft": ["swing", Vector2(-0.34, 0.04), 100.0], "WallDoorRight": ["swing", Vector2(0.34, 0.04), -100.0],
	"WallCornerDoor": ["swing", Vector2(0.03, -0.33), -85.0],
	"PantryDoorLeft": ["swing", Vector2(-0.335, -0.29), 100.0], "PantryDoorRight": ["swing", Vector2(0.335, -0.29), -100.0],
	"PantryTopLeft": ["swing", Vector2(-0.335, -0.29), 100.0], "PantryTopRight": ["swing", Vector2(0.335, -0.29), -100.0],
	"SinkDoorLeft": ["swing", Vector2(-0.415, -0.21), 100.0], "SinkDoorRight": ["swing", Vector2(0.415, -0.21), -100.0],
	"FridgeDoor": ["swing", Vector2(0.405, -0.335), -100.0], "FreezerDoor": ["swing", Vector2(0.405, -0.335), -100.0],
	"OvenDoor": ["drop", Vector2(0.23, -0.29), 85.0], "DishwasherDoor": ["drop", Vector2(0.12, -0.28), 85.0], "StoveDrawer": ["slide", 0.4],
	"NightstandDrawer1": ["slide", 0.28], "NightstandDrawer2": ["slide", 0.28],
	"LockerDoor1": ["swing", Vector2(-0.53, -0.205), 105.0], "LockerDoor2": ["swing", Vector2(-0.17, -0.205), 105.0], "LockerDoor3": ["swing", Vector2(0.19, -0.205), 105.0],
	"WorkbenchDrawer1": ["slide", 0.38], "WorkbenchDrawer2": ["slide", 0.38], "VendingDoor": ["swing", Vector2(-0.46, -0.3), 95.0],
	"CrateLid": ["drop", Vector2(0.6, 0.33), -80.0], "FirstAidDoor": ["swing", Vector2(-0.225, -0.075), 110.0],
	"DresserDrawer1": ["slide", 0.32], "DresserDrawer2": ["slide", 0.32], "DresserDrawer3": ["slide", 0.32], "DresserDrawer4": ["slide", 0.32],
	"WardrobeDoorLeft": ["swing", Vector2(-0.548, -0.262), 100.0], "WardrobeDoorRight": ["swing", Vector2(0.548, -0.262), -100.0],
	"WasherDoor": ["swing", Vector2(-0.24, -0.3), 100.0], "WasherDoorLeft": ["swing", Vector2(-0.59, -0.3), 100.0], "WasherDoorRight": ["swing", Vector2(0.11, -0.3), 100.0],
	"SafeDoor": ["swing", Vector2(0.27, -0.22), -105.0],
	"DeskDrawer1": ["slide", 0.4], "DeskDrawer2": ["slide", 0.4], "DeskDrawer3": ["slide", 0.4],
}


## What can be looted besides whatever is in OPENS. It is highlighted in yellow.
const LOOTABLE := ["CounterCase", "CounterSink", "CounterCorner", "Dishwasher", "Stove", "Fridge", "WallCabinet", "WallCabinetCorner", "Pantry",
	"SinkCabinet", "Nightstand", "NightstandPlain", "Desk", "FilingCabinet", "Register", "BoxesBig", "BoxesSmall",
	"RackLong", "RackShort", "RackThingsA", "RackThingsB", "RackThingsShort", "StoreShelf", "GoodsA", "GoodsB", "GoodsC",
	"Lockers", "Workbench", "WorkbenchThings", "VendingMachine", "VendingSnacks", "Crate", "CrateStraw", "FirstAidCabinet",
	"Dresser", "Wardrobe", "WardrobeClothes", "Washer", "WasherDryer", "Safe", "TrashCan", "TrashThings"]


## The furniture a kind of room may have, as [name, chance, most, area], in order.
static func items_for(room_type: String) -> Array:
	var found := []
	for item: String in ITEMS:
		var rule: Array = ITEMS[item].rooms.get(room_type, [])
		if not rule.is_empty():
			found.append([item, rule[0], rule[1], rule[2] if rule.size() > 2 else 0.0])
	return found


## Where a drawer or door is when it is this far open, from 0 to 1, beside where it is made.
static func opened(piece: String, amount := 1.0) -> Transform3D:
	var way: Array = OPENS[piece]
	if way[0] == "slide":
		return Transform3D(Basis.IDENTITY, Vector3(0, 0, -way[1] * amount))
	var swings: bool = way[0] == "swing"
	var hinge := Vector3(way[1].x, 0, way[1].y) if swings else Vector3(0, way[1].x, way[1].y)
	var turn := Basis(Vector3.UP if swings else Vector3.LEFT, deg_to_rad(way[2] * amount))
	return Transform3D(turn, hinge - turn * hinge)


static func lootable(piece: String) -> bool:
	return OPENS.has(piece) or LOOTABLE.has(piece)


## True when this kind of room gets any furniture.
static func furnishes(room_type: String) -> bool:
	return ITEMS.values().any(func(item: Dictionary) -> bool: return item.rooms.has(room_type))
