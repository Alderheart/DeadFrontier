class_name ModelLibrary
extends RefCounted
## Every decoration and world object the game has, in groups, with what can vary about
## each: its shape, its parts and its colors. The admin site shows all of it (see
## tools/export_library.gd), and whatever builds a place out of models can ask pieces_of()
## for one.
##
## The models themselves stay where they were. This only knows which meshes make up a
## thing. A finished model that no script makes goes in library/models/<group>/, and is
## listed by itself.
##
## Sizes are world units, as big as the game draws them. Models stand on the origin and
## face -Z.

## Tabs on the admin site, in order.
const GROUPS := { "furniture": "Furniture", "street": "Street", "cars": "Cars", "trees": "Trees", "plants": "Plants", "yard": "Yard" }

## Where finished meshes come from: the model, its picture, the script that makes both,
## and how much bigger the game draws them.
const SOURCES := {
	"furniture": { "model": "res://map/houses/furniture.glb", "picture": "res://map/houses/furniture.png", "script": "make_furniture.gd", "scale": Furniture.SIZE },
	"street": { "model": "res://map/street/street_objects.glb", "picture": "res://map/street/street_objects.png", "script": "make_street_objects.gd", "scale": 1.0 },
	"cars": { "model": "res://map/street/cars.glb", "picture": "res://map/street/cars.png", "script": "make_cars.gd", "scale": 1.0 },
	"clean_cars": { "model": "res://map/street/clean_cars.glb", "picture": "res://map/street/clean_cars.png", "script": "make_cars.gd", "scale": 1.0 },
}
## The folder of finished models, and the extra group of anything in it that has none.
const HAND_MADE := "res://library/models"

## Colors to start from for each part that takes one. The site also takes any other.
const TINTS := ["ffffff", "e3d8c4", "b8b0a6", "a7b39c", "9aa7b5", "c99a80", "6f6a64"]
const LEAF_COLORS := ["48672f", "527637", "3d5a30", "6d9143", "5d833e", "c98a2b", "b5532a", "8f3426"]
const BARKS := ["5a4838", "635141", "5a4434", "a19c8e", "5e4d3e", "6c5a48", "3b332c"]
## What the parts are called.
const PARTS := { "wood": "Wood", "cloth": "Cloth", "cabinet": "Cabinets", "worktop": "Worktop", "vase": "Vase", "metal": "Metal", "paint": "Paint", "leaves": "Leaves", "bark": "Bark", "grass": "Grass" }

const YES_NO := { "yes": "Yes", "no": "No" }
const OPEN := { "name": "Open", "values": { "no": "Closed", "yes": "Open" } }
## Put after the name of a drawer or door to have it open.
const OPENED := "@open"
const LENGTHS := { "Long": "Long", "Short": "Medium", "Narrow": "Short" }
## How many different ones of each kind of tree and bush there are to pick from. The
## game grows them from any number.
const SHAPES := 8

## One mesh of a thing: where it is from, its name there, which color it takes, and where
## it stands. `mesh` may name options in braces, for the value picked.
##   { "source", "mesh", "part", "at", "turn" }
## A thing:
##   { "id", "name", "group", "section",
##     "options": { id: { "name", "values": { id: name } } },
##     "pieces": [what is always there],
##     "adds": { option: { value: [what that adds] } },
##     "palettes": { part: [colors], in place of the usual ones } }
static var _things: Array[Dictionary] = []


## Everything there is, in the order it is shown.
static func things() -> Array[Dictionary]:
	if _things.is_empty():
		_furniture()
		_street()
		_cars()
		_trees()
		_plants()
		_yard()
		_hand_made()
	return _things


static func thing(id: String) -> Dictionary:
	for one in things():
		if one.id == id:
			return one
	return {}


## The first value of each option.
static func usual(of: Dictionary) -> Dictionary:
	var choice := {}
	for option: String in of.options:
		choice[option] = of.options[option].values.keys()[0]
	return choice


## Every way to pick a value for each option.
static func choices(of: Dictionary) -> Array[Dictionary]:
	var all: Array[Dictionary] = [{}]
	for option: String in of.options:
		var more: Array[Dictionary] = []
		for so_far in all:
			for value: String in of.options[option].values:
				more.append(so_far.merged({ option: value }))
		all = more
	return all


## The meshes a thing is made of, for a value of each option.
static func pieces_of(of: Dictionary, choice: Dictionary) -> Array[Dictionary]:
	var pieces: Array[Dictionary] = []
	if of.id in ["couch", "armchair"]:
		return _couch(choice)
	if of.id == "pew":
		return _pew(choice)
	if of.id == "metal_rack":
		return _rack(choice)
	var found: Array = of.pieces.duplicate()
	for option: String in of.adds:
		found.append_array(of.adds[option].get(choice[option], []))
	for piece: Dictionary in found:
		pieces.append(piece.merged({ "mesh": piece.mesh.format(choice) }, true))
	return pieces


## The colors a part of a thing can start from, the usual one first.
static func palette(of: Dictionary, part: String) -> Array:
	if of.palettes.has(part):
		return of.palettes[part]
	match part:
		"wood": return FurnitureRules.WOODS
		"cabinet": return FurnitureRules.CABINETS
		"worktop": return FurnitureRules.WORKTOPS
		"vase": return FurnitureRules.VASES
		"paint": return Cars.PAINTS.keys()
		"metal": return FurnitureRules.METALS
		# As light as Furniture makes it.
		"cloth": return FurnitureRules.CLOTH.map(func(color: String) -> String: return Color(color).lightened(0.35).to_html(false))
	return TINTS


# --- What there is ---

static func _add(id: String, name: String, group: String, section: String, pieces: Array, more := {}) -> void:
	_things.append({ "id": id, "name": name, "group": group, "section": section, "pieces": pieces,
			"options": more.get("options", {}), "adds": more.get("adds", {}), "palettes": more.get("palettes", {}) })


static func _piece(source: String, mesh: String, part := "", at := Vector3.ZERO, turn := 0.0) -> Dictionary:
	return { "source": source, "mesh": mesh, "part": part, "at": at, "turn": turn }


static func _indoors(mesh: String, part := "", down := 0.0) -> Dictionary:
	return _piece("furniture", mesh, part, Vector3(0, -down, 0) * Furniture.SIZE)


static func _option(name: String, values: Dictionary) -> Dictionary:
	return { "name": name, "values": values }


static func _furniture() -> void:
	var add := func(id: String, name: String, section: String, pieces: Array, more := {}) -> void: _add(id, name, "furniture", section, pieces, more)
	const STYLES := { "0": "Square", "1": "Flared", "2": "Low" }
	add.call("couch", "Couch", "Seating", [], { "options": { "style": _option("Style", STYLES), "seats": _option("Seats", { "2": "2", "3": "3", "4": "4" }),
			"corner": _option("Corner", { "none": "None", "left": "Left", "right": "Right" }) } })
	add.call("armchair", "Armchair", "Seating", [], { "options": { "style": _option("Style", STYLES) } })
	add.call("dining_chair", "Dining chair", "Seating", [_indoors("Chair{back}", "wood")], { "options": { "back": _option("Back", { "Slats": "Slats", "Panel": "Panel" }) } })
	add.call("office_chair", "Office chair", "Seating", [_indoors("OfficeChair", "cloth")])
	add.call("stool", "Stool", "Seating", [], { "options": { "kind": _option("Kind", { "cushion": "Cushion", "wood": "Wood", "bar": "Bar stool" }) },
			"adds": { "kind": { "cushion": [_indoors("StoolLegs", "wood"), _indoors("StoolPad", "cloth")], "wood": [_indoors("StoolWood", "wood")], "bar": [_indoors("Stool", "wood")] } } })
	add.call("hall_bench", "Hallway bench", "Seating", [_indoors("Bench{length}", "wood"), _indoors("BenchPad{length}", "cloth")], { "options": { "length": _option("Length", LENGTHS) } })

	add.call("pew", "Pew", "Church", [], { "options": { "length": _option("Length", { "4": "Long", "3": "Medium", "2": "Short", "1": "One seat" }),
			"cushion": _option("Cushion", YES_NO), "books": _option("Hymn books", YES_NO) } })
	add.call("lectern", "Pastor's stand", "Church", [_indoors("Lectern", "wood")], { "options": { "things": _option("Bible and microphone", YES_NO) },
			"adds": { "things": { "yes": [_indoors("LecternThings")] } } })
	# Made to hang on the wall.
	add.call("wall_cross", "Wall cross", "Church", [_indoors("Cross", "wood", 1.2)])

	add.call("store_shelf", "Store shelf", "Shops and offices", [_indoors("StoreShelf", "metal")], { "options": { "goods": _option("Goods", { "A": "Some", "B": "Others", "C": "More", "none": "Empty" }) },
			"adds": { "goods": { "A": [_indoors("GoodsA")], "B": [_indoors("GoodsB")], "C": [_indoors("GoodsC")] } } })
	add.call("sales_counter", "Sales counter", "Shops and offices", [_indoors("SalesCounter", "wood")], { "options": { "register": _option("Register and bell", YES_NO) },
			"adds": { "register": { "yes": [_indoors("Register")] } } })
	add.call("boxes", "Cardboard boxes", "Shops and offices", [_indoors("Boxes{size}")], { "options": { "size": _option("Stack", { "Big": "Big", "Small": "Small" }) } })
	add.call("filing_cabinet", "Filing cabinet", "Shops and offices", [_indoors("FilingCabinet", "metal")])
	add.call("lockers", "Lockers", "Shops and offices", [_indoors("Lockers", "metal")], { "options": { "open": OPEN },
			"adds": { "open": _opening(_same_tint(["LockerDoor1", "LockerDoor2", "LockerDoor3"], "metal")) } })
	add.call("vending_machine", "Vending machine", "Shops and offices", [_indoors("VendingMachine", "cloth")], { "options": { "snacks": _option("Snacks left", YES_NO), "open": OPEN },
			"adds": { "snacks": { "yes": [_indoors("VendingSnacks")] }, "open": _opening([["VendingDoor", "cloth"]]) } })
	# Made to hang on the wall.
	add.call("first_aid_cabinet", "First-aid cabinet", "Shops and offices", [_indoors("FirstAidCabinet", "", 1.15)], { "options": { "open": OPEN },
			"adds": { "open": _opening([["FirstAidDoor", ""]], 1.15) } })
	add.call("workbench", "Workbench", "Garage and storage", [_indoors("Workbench")], { "options": { "things": _option("Tools and things", YES_NO), "open": OPEN },
			"adds": { "things": { "yes": [_indoors("WorkbenchThings")] }, "open": _opening([["WorkbenchDrawer1", ""], ["WorkbenchDrawer2", ""]]) } })
	add.call("crate", "Wooden crate", "Garage and storage", [_indoors("Crate"), _indoors("CrateStraw")], { "options": { "open": OPEN },
			"adds": { "open": _opening([["CrateLid", ""]]) } })
	add.call("potted_plant", "Potted plant", "Lamps and decoration", [_indoors("PlantPot", "vase"), _indoors("PlantLeaves")])

	add.call("dining_table", "Dining table", "Tables and desks", [_indoors("Table{size}", "wood")], {
			"options": { "size": _option("Size", { "4": "Seats 4", "6": "Seats 6", "8": "Seats 8", "Round": "Round" }), "flowers": _option("Flowers", { "no": "No", "yes": "Yes" }) },
			"adds": { "flowers": { "yes": [_indoors("VaseTable", "vase"), _indoors("VaseFlowers")] } } })
	add.call("coffee_table", "Coffee table", "Tables and desks", [_indoors("CoffeeTable", "wood")], { "options": { "things": _option("Things on it", YES_NO) },
			"adds": { "things": { "yes": [_indoors("CoffeeTableThings")] } } })
	add.call("lamp_table", "Side table", "Tables and desks", [_indoors("LampTable", "wood")], { "options": { "lamp": _option("Lamp", YES_NO) },
			"adds": { "lamp": { "yes": [_indoors("TableLampFoot", "vase"), _indoors("TableLamp")] } } })
	add.call("desk", "Desk", "Tables and desks", [_indoors("Desk", "wood")], { "options": { "computer": _option("Computer", YES_NO), "open": OPEN },
			"adds": { "computer": { "yes": [_indoors("Computer")] }, "open": _opening(_same_tint(FurnitureRules.DESK_DRAWERS, "wood")) } })

	add.call("bed", "Bed", "Bedroom", [_indoors("Bed{size}", "wood"), _indoors("Mattress{size}"), _indoors("Cover{size}", "cloth")],
			{ "options": { "size": _option("Size", { "Double": "Double", "Single": "Single" }) } })
	add.call("nightstand", "Nightstand", "Bedroom", [], { "options": { "lamp": _option("Lamp", YES_NO), "open": OPEN },
			"adds": { "lamp": { "yes": [_indoors("Nightstand", "wood")], "no": [_indoors("NightstandPlain", "wood")] }, "open": _opening(_same_tint(FurnitureRules.NIGHTSTAND_DRAWERS, "wood")) } })

	add.call("dresser", "Dresser", "Bedroom", [_indoors("Dresser", "wood")], { "options": { "things": _option("Things on it", YES_NO), "open": OPEN },
			"adds": { "things": { "yes": [_indoors("DresserThings")] }, "open": _opening(_same_tint(["DresserDrawer1", "DresserDrawer2", "DresserDrawer3", "DresserDrawer4"], "wood")) } })
	add.call("wardrobe", "Wardrobe", "Bedroom", [_indoors("Wardrobe", "wood")], { "options": { "clothes": _option("Clothes", YES_NO), "open": OPEN },
			"adds": { "clothes": { "yes": [_indoors("WardrobeClothes")] }, "open": _opening(_same_tint(["WardrobeDoorLeft", "WardrobeDoorRight"], "wood")) } })
	add.call("washer", "Washing machine", "Bathroom", [_indoors("Washer")], { "options": { "open": OPEN }, "adds": { "open": _opening([["WasherDoor", ""]]) } })
	add.call("washer_dryer", "Washer and dryer", "Bathroom", [_indoors("WasherDryer")], { "options": { "open": OPEN },
			"adds": { "open": _opening([["WasherDoorLeft", ""], ["WasherDoorRight", ""]]) } })
	add.call("safe", "Safe", "Shops and offices", [_indoors("Safe")], { "options": { "open": OPEN }, "adds": { "open": _opening([["SafeDoor", ""]]) } })
	add.call("indoor_trash_can", "Indoor trash can", "Shops and offices", [_indoors("TrashCan", "metal")], { "options": { "trash": _option("Trash", YES_NO) },
			"adds": { "trash": { "yes": [_indoors("TrashThings")] } } })

	add.call("bookshelf", "Bookshelf", "Shelves and TV", [_indoors("Bookshelf", "wood")], { "options": { "books": _option("Books", { "A": "Full", "B": "Half full", "none": "Empty" }) },
			"adds": { "books": { "A": [_indoors("BooksA")], "B": [_indoors("BooksB")] } } })
	add.call("low_bookshelf", "Low bookshelf", "Shelves and TV", [_indoors("BookshelfLow", "wood")], { "options": { "books": _option("Books", YES_NO) },
			"adds": { "books": { "yes": [_indoors("BooksLow")] } } })
	add.call("shoe_rack", "Shoe rack", "Shelves and TV", [_indoors("ShoeRack{length}", "wood"), _indoors("Shoes{length}")], { "options": { "length": _option("Length", LENGTHS) } })
	add.call("tv", "TV on a stand", "Shelves and TV", [_indoors("Tv{size}", "wood")], { "options": { "size": _option("Size", { "Big": "Big", "Small": "Small" }) } })

	add.call("floor_lamp", "Floor lamp", "Lamps and decoration", [_indoors("FloorLamp")])
	add.call("floor_vase", "Floor vase", "Lamps and decoration", [_indoors("VaseFloor", "vase")], { "options": { "branches": _option("Branches", YES_NO) },
			"adds": { "branches": { "yes": [_indoors("VaseBranches")] } } })
	# Made to stand on a table, 0.8 high.
	add.call("table_vase", "Table vase", "Lamps and decoration", [_indoors("VaseTable", "vase", 0.8)], { "options": { "flowers": _option("Flowers", YES_NO) },
			"adds": { "flowers": { "yes": [_indoors("VaseFlowers", "", 0.8)] } } })
	add.call("rug", "Rug", "Lamps and decoration", [_piece("made", "rug/{kind}")], { "options": { "kind": _option("Kind", _named(FurnitureRules.RUGS)) } })
	add.call("painting", "Painting", "Lamps and decoration", [_piece("made", "painting/{kind}")], { "options": { "kind": _option("Kind", _named(FurnitureRules.PAINTINGS)) } })
	add.call("light_switch", "Light switch", "Lamps and decoration", [_piece("made", "switch")])

	for part: Array in [["drawers", "counter_drawers", "Counter with drawers"], ["cupboard", "counter_doors", "Counter with doors"], ["sink", "kitchen_sink", "Kitchen sink"],
			["corner", "counter_corner", "Corner counter"], ["dishwasher", "dishwasher", "Dishwasher"]]:
		# Without what hangs over it, which is listed by itself.
		_add_opening(part[1], part[2], FurnitureRules.COUNTERS[part[0]][1].filter(func(piece: Array) -> bool: return not piece[0] in FurnitureRules.HANGING))
	_add_opening("pantry", "Pantry cupboard", FurnitureRules.COUNTERS.pantry[1])
	add.call("island", "Kitchen island", "Kitchen", [_indoors("Island{length}", "cabinet"), _indoors("IslandTop{length}", "worktop")],
			{ "options": { "length": _option("Length", { "Long": "Long", "Short": "Short" }) }, "adds": { "length": { "Long": _island_counters(3), "Short": _island_counters(2) } } })
	_add_opening("fridge", "Fridge", FurnitureRules.COUNTERS.fridge[1])
	var stove := FurnitureRules.COUNTERS.stove[1].filter(func(piece: Array) -> bool: return piece[0] != "Hood")
	_add_opening("stove", "Stove", stove, { "hood": _option("Hood above", YES_NO) }, { "hood": { "yes": [_indoors("Hood")] } })
	# Made to hang on the wall, and to stand on a counter.
	_add_opening("wall_cabinet", "Wall cabinet", FurnitureRules.WALL_CABINET, {}, {}, 1.5)
	_add_opening("wall_cabinet_corner", "Corner wall cabinet", [["WallCabinetCorner", "cabinet"], ["WallCornerDoor", "cabinet"]], {}, {}, 1.5)
	add.call("microwave", "Microwave", "Kitchen", [_indoors("Microwave", "", 0.92)])

	add.call("metal_rack", "Metal rack", "Garage and storage", [], { "options": { "size": _option("Size", { "Long": "Long", "Short": "Short" }), "things": _option("Things on it", { "A": "Some", "B": "Others", "none": "Nothing" }) } })

	add.call("shower", "Shower", "Bathroom", [_indoors("Shower")])
	add.call("toilet", "Toilet", "Bathroom", [_indoors("Toilet")])
	add.call("bathroom_sink", "Bathroom sink", "Bathroom", [_indoors("Sink{kind}")], { "options": { "kind": _option("Kind", { "Cabinet": "Cabinet", "Pedestal": "Pedestal" }) },
			"adds": { "kind": { "Cabinet": [_indoors("SinkDoorLeft"), _indoors("SinkDoorRight")] } } })


## Something for the kitchen with drawers or doors, each piece as FurnitureRules has it:
## [mesh, what tints it]. It can be shown closed or open.
static func _add_opening(id: String, name: String, parts: Array, options := {}, adds := {}, down := 0.0) -> void:
	var opens := parts.filter(func(part: Array) -> bool: return FurnitureRules.OPENS.has(part[0]))
	var stays := parts.filter(func(part: Array) -> bool: return not FurnitureRules.OPENS.has(part[0])).map(func(part: Array) -> Dictionary: return _indoors(part[0], part[1], down))
	if not opens.is_empty():
		options = options.merged({ "open": OPEN })
		adds = adds.merged({ "open": _opening(opens, down) })
	_add(id, name, "furniture", "Kitchen", stays, { "options": options, "adds": adds })


## The drawers and doors of a thing, closed and open.
static func _opening(parts: Array, down := 0.0) -> Dictionary:
	return { "no": parts.map(func(part: Array) -> Dictionary: return _indoors(part[0], part[1], down)),
			"yes": parts.map(func(part: Array) -> Dictionary: return _indoors(part[0] + OPENED, part[1], down)) }


static func _same_tint(meshes: Array, part: String) -> Array:
	return meshes.map(func(mesh: String) -> Array: return [mesh, part])


static func _island_counters(count: int) -> Array:
	return Furniture._under_island(Vector2.ZERO, Vector2.UP, count, 0, Color.WHITE).map(func(part: Dictionary) -> Dictionary:
		return _piece("furniture", part.kind, "cabinet", Vector3(part.at.x, 0, part.at.y) * Furniture.SIZE, part.turn))


static func _rack(choice: Dictionary) -> Array[Dictionary]:
	var pieces: Array[Dictionary] = [_indoors("Rack" + choice.size)]
	if choice.things != "none":
		pieces.append(_indoors("RackThings" + (choice.things if choice.size == "Long" else "Short")))
	return pieces


## Names for keys that are words already.
static func _named(from: Dictionary) -> Dictionary:
	var names := {}
	for key: String in from:
		names[key] = key.capitalize()
	return names


static func _street() -> void:
	var kinds := { "Signs and lights": { "TrafficLight": "Traffic light", "StopSign": "Stop sign", "StreetLight": "Street light", "BusStop": "Bus stop sign" },
			"On the sidewalk": { "BusShelter": "Bus shelter", "Bench": "Bench", "TrashCan": "Trash can", "Mailbox": "Mailbox", "Hydrant": "Fire hydrant" },
			"Around buildings": { "Dumpster": "Dumpster", "Pallets": "Pallets of goods", "Bollard": "Bollard", "LampPost": "Globe lamp", "FlagPole": "Flagpole", "ShelterPost": "Post of a shelter",
					"PicnicTable": "Picnic table", "Swings": "Swings", "PlaySet": "Playground tower" } }
	for section: String in kinds:
		for mesh: String in kinds[section]:
			_add(mesh.to_snake_case(), kinds[section][mesh], "street", section, [_piece("street", mesh)])
	_power_pole()


static func _power_pole() -> void:
	_add("power_pole", "Power pole", "street", "Signs and lights", [_piece("street", "PowerPole")], {
			"options": { "carries": _option("Carries", { "cables": "Cables", "transformers": "Transformers", "corner": "Cables both ways" }) },
			"adds": { "carries": { "transformers": [_piece("street", "Transformers")], "corner": [_piece("street", "SideArm")] } } })


static func _cars() -> void:
	for mesh: String in Vehicle.KINDS:
		var values := { "old": "Broken down" }
		var adds := { "old": [_piece("cars", mesh, "paint"), _piece("cars", mesh + "Trunk", "paint")] }
		if Cars.KINDS.has("Crashed" + mesh):
			values.crashed = "Crashed"
			adds.crashed = [_piece("cars", "Crashed" + mesh, "paint"), _piece("cars", "Crashed" + mesh + "Trunk", "paint")]
		values.clean = "Clean"
		# With its wheels, which are meshes of their own.
		adds.clean = [_piece("clean_cars", mesh, "paint"), _piece("clean_cars", mesh + "Trunk", "paint")]
		_add(mesh.to_snake_case(), Vehicle.KINDS[mesh], "cars", "Cars", [], { "options": { "condition": _option("Condition", values) }, "adds": { "condition": adds } })


static func _shapes() -> Dictionary:
	var shapes := {}
	for i in range(1, SHAPES + 1):
		shapes[str(i)] = str(i)
	return shapes


static func _trees() -> void:
	for species: String in TreeKit.SPECIES:
		var recipe: Dictionary = TreeKit.SPECIES[species]
		_add(species, species.capitalize(), "trees", "Trees", [_piece("made", "tree/%s/{shape}" % species)], { "options": { "shape": _option("Shape", _shapes()) },
				"palettes": { "leaves": _first(recipe.tint, LEAF_COLORS), "bark": _first(recipe.bark, BARKS) } })


## A palette that starts with a color of its own.
static func _first(color: Color, rest: Array) -> Array:
	var own := color.to_html(false)
	return [own] + rest.filter(func(other: String) -> bool: return other != own)


static func _plants() -> void:
	const BUSH_NAMES := ["Round bush", "Wide bush", "Tall bush", "Low bush"]
	for i in PlantBed.BUSHES.size():
		_add("bush_%d" % (i + 1), BUSH_NAMES[i], "plants", "Bushes", [_piece("made", "bush/%d/{shape}" % i)], { "options": { "shape": _option("Shape", _shapes()) },
				"palettes": { "leaves": _first(PlantBed.BUSHES[i].leaves, LEAF_COLORS) } })
	# White is the ground's grass as it is painted. The others are the colors of parks and the like.
	var ground := ["ffffff"]
	for kind: String in PlantBed.AREAS:
		ground.append(WorldMap.AREA_COLORS[kind].to_html(false))
	for row: Array in [["short_grass", "Short grass", PlantBed.SHORT_ROW], ["tall_grass", "Tall grass", PlantBed.TALL_ROW]]:
		_add(row[0], row[1], "plants", "Grass and flowers", [_piece("made", "plant/%d/{shape}" % row[2])], { "options": { "shape": _option("Shape", _shapes()) }, "palettes": { "grass": ground } })
	var rows := {}
	for i in PlantBed.FLOWER_ROWS.size():
		rows[str(PlantBed.FLOWER_ROWS[i])] = str(i + 1)
	_add("flower", "Flower", "plants", "Grass and flowers", [_piece("made", "plant/{shape}/{kind}")], { "options": { "kind": _option("Kind", _shapes()), "shape": _option("Shape", rows) }, "palettes": { "grass": ground } })


static func _yard() -> void:
	const LENGTH := { "1": "1 panel", "2": "2 panels", "4": "4 panels" }
	var fences := { "privacy": "Board fence", "picket": "Picket fence", "chain": "Chain-link fence", "screen": "Black screened fence", "railing": "Porch railing" }
	for kind: String in fences:
		var tints: Array = BackyardMaker.FENCE_TINTS[kind] if BackyardMaker.FENCE_TINTS.has(kind) else BackyardMaker.PORCH_TINTS if kind == "railing" else ([Color.WHITE] as Array)
		_add(kind + "_fence" if kind != "railing" else "porch_railing", fences[kind], "yard", "Fences", [_piece("made", "fence/%s/{length}" % kind)], { "options": { "length": _option("Length", LENGTH) },
				"palettes": { "": tints.map(func(tint: Color) -> String: return tint.to_html(false)) } })
	_add("map_fence", "Plain fence", "yard", "Fences", [_piece("made", "fence/fence/{length}")], { "options": { "length": _option("Length", LENGTH) }, "palettes": { "": TINTS } })
	# Others the map marks, which are plain blocks.
	for kind: Array in [["wall", "Low wall"], ["hedge", "Hedge"]]:
		_add("map_" + kind[0], kind[1], "yard", "Fences", [_piece("made", "block/%s/{length}" % kind[0])], { "options": { "length": _option("Length", LENGTH) },
				"palettes": { "": [MapChunk.FENCE_COLORS[kind[0]].to_html(false)] + TINTS.slice(1) } })
	_add("garden_bed", "Garden bed", "yard", "Garden", [_piece("street", "Garden{kind}")], { "options": { "kind": _option("Growing", { "Greens": "Greens", "Tomatoes": "Tomatoes", "Flowers": "Flowers" }) } })
	_add("patio_table", "Patio table", "yard", "Patio and pool", [_piece("street", "PatioTable")])
	_add("porch_floor", "Porch floor", "yard", "Patio and pool", [_piece("made", "boards")], { "palettes": { "": BackyardMaker.PORCH_TINTS.map(func(tint: Color) -> String: return tint.to_html(false)) } })
	_add("pool", "Pool", "yard", "Patio and pool", [_piece("made", "pool/{size}/{corners}/{water}")], { "options": { "size": _option("Size", { "0": "Big", "1": "Medium", "2": "Small" }),
			"corners": _option("Corners", { "square": "Square", "cut": "Cut off" }), "water": _option("Water", { "clear": "Clear", "green": "Gone green" }) } })
	_add("pool_ladder", "Pool ladder", "yard", "Patio and pool", [_piece("street", "PoolLadder")])


## Models put in library/models/ by hand, a folder for each group.
static func _hand_made() -> void:
	for group: String in GROUPS:
		var folder := HAND_MADE.path_join(group)
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file in ResourceLoader.list_directory(folder):
			if file.get_extension() == "glb":
				var called := file.get_basename()
				_add(called, called.capitalize(), group, "Made by hand", [_piece("hand", folder.path_join(file))])


## Put together as Furniture does it.
static func _couch(choice: Dictionary) -> Array[Dictionary]:
	var corner: float = { "left": -1.0, "right": 1.0 }.get(choice.get("corner", "none"), 0.0)
	var made := Furniture._couch(Vector2.ZERO, Vector2.UP, int(choice.get("seats", "1")), { "style": int(choice.style), "tint": Color.WHITE }, corner)
	var pieces: Array[Dictionary] = []
	for part: Dictionary in made.pieces:
		pieces.append(_piece("furniture", part.kind, "cloth", Vector3(part.at.x, 0, part.at.y) * Furniture.SIZE, part.turn))
	return pieces


## The same for a pew.
static func _pew(choice: Dictionary) -> Array[Dictionary]:
	var books := []
	books.resize(int(choice.length))
	books.fill(choice.books == "yes")
	var pieces: Array[Dictionary] = []
	for part: Dictionary in Furniture._pew(Vector2.ZERO, Vector2.UP, books, choice.cushion == "yes", Color.WHITE, Color.WHITE):
		var tinted: String = { "PewCushion": "cloth", "PewBooks": "" }.get(part.kind, "wood")
		pieces.append(_piece("furniture", part.kind, tinted, Vector3(part.at.x, 0, part.at.y) * Furniture.SIZE, part.turn))
	return pieces


# --- Meshes ---

## How a surface is drawn, and with which picture. The admin site has a shader for each.
##   picture: the picture, tinted        car: only where the picture is half see-through
##   rough: bark and bushes, laid on from the side a face looks to
##   leaves: sprays on flat cards        plant: grass and flowers       pool: the water
##   plain: no picture
const PICTURES := {
	"rugs": "res://map/houses/rugs.png", "yard": "res://map/yards/yard.png", "foliage": "res://map/trees/foliage.png",
	"bark": "res://map/trees/bark.png", "leaves": "res://map/trees/leaves.png", "plants": "res://map/plants/plants.png",
}


## The surfaces of a mesh a piece names, each { "look", "picture", "part", "vertices",
## "normals", "uvs", "colors" }. `part` is there where the mesh decides which color goes
## where, and `colors` are then what that color is multiplied with.
static func surfaces(source: String, mesh: String) -> Array[Dictionary]:
	if source == "made":
		return _make(mesh)
	if source == "hand":
		return _read_hand_made(mesh)
	var from: Dictionary = SOURCES[source]
	var scene: Node3D = load(from.model).instantiate()
	var found: Array[Dictionary] = []
	var main: MeshInstance3D = scene.get_node(NodePath(mesh.trim_suffix(OPENED)))
	var moved := FurnitureRules.opened(String(main.name)) if mesh.ends_with(OPENED) else Transform3D.IDENTITY
	for one: MeshInstance3D in [main] + main.get_children():
		var place := Transform3D(Basis.from_scale(Vector3.ONE * float(from.scale)), Vector3.ZERO) * (moved if one == main else one.transform)
		found.append(_read(one.mesh, 0, place, "car" if source.ends_with("cars") else "picture", from.picture))
	scene.free()
	return found


static func _read(mesh: Mesh, number: int, place: Transform3D, look: String, picture: String) -> Dictionary:
	var arrays := mesh.surface_get_arrays(number)
	var points: PackedVector3Array = place * arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = Transform3D(place.basis.orthonormalized(), Vector3.ZERO) * arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
	var surface := { "look": look, "picture": picture, "vertices": PackedVector3Array(), "normals": PackedVector3Array(), "uvs": PackedVector2Array(), "colors": PackedColorArray() }
	for index in indices:
		surface.vertices.append(points[index])
		surface.normals.append(normals[index])
		surface.uvs.append(arrays[Mesh.ARRAY_TEX_UV][index] if arrays[Mesh.ARRAY_TEX_UV] != null else Vector2.ZERO)
	return surface


## A model somebody finished in another program. Its picture is the color picture of its material.
static func _read_hand_made(file: String) -> Array[Dictionary]:
	var scene: Node3D = load(file).instantiate()
	var found: Array[Dictionary] = []
	for one: MeshInstance3D in ([scene] if scene is MeshInstance3D else []) + scene.find_children("*", "MeshInstance3D", true, false):
		var place := Transform3D.IDENTITY
		var up: Node = one
		while up is Node3D:
			place = (up as Node3D).transform * place
			up = up.get_parent()
		for number in one.mesh.get_surface_count():
			var material := one.get_active_material(number) as BaseMaterial3D
			var surface := _read(one.mesh, number, place, "picture", "")
			if material and material.albedo_texture:
				surface.image = material.albedo_texture.get_image()
			else:
				surface.look = "plain"
			if material and material.albedo_color != Color.WHITE:
				surface.colors.resize(surface.vertices.size())
				surface.colors.fill(material.albedo_color.srgb_to_linear())
			found.append(surface)
	scene.free()
	return found


## Meshes that the game builds in code, by a name such as "tree/oak/3".
static func _make(called: String) -> Array[Dictionary]:
	var words := called.split("/")
	var builder := MeshBuilder.new()
	match words[0]:
		"rug":
			Furniture._add_picture(builder, { "at": Vector2.ZERO, "turn": 0.0 }, FurnitureRules.RUGS[words[1]], 0.01, Basis.IDENTITY)
			return [_built(builder, "picture", "rugs")]
		"painting", "switch":
			var place: Rect2 = FurnitureRules.PAINTINGS[words[1]] if words[0] == "painting" else FurnitureRules.SWITCH
			Furniture._add_picture(builder, { "at": Vector2.ZERO, "turn": 0.0 }, place, place.size.y / FurnitureRules.RUG_PIXELS * Furniture.SIZE / 2.0, Furniture.HUNG)
			return [_built(builder, "picture", "rugs")]
		"tree":
			return _tree(words[1], int(words[2]))
		"bush":
			var bed := PlantBed.new(Vector2i.ZERO)
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(called)
			var recipe: Dictionary = PlantBed.BUSHES[int(words[1])]
			bed.draw_bush(Vector2.ZERO, recipe, rng.randf_range(recipe.radius[0], recipe.radius[1]), rng)
			return [_built(bed.leaves, "rough", "leaves", "leaves", recipe.leaves)]
		"plant":
			var bed := PlantBed.new(Vector2i.ZERO)
			bed.draw_picture(Vector2.ZERO, int(words[1]), int(words[2]) - 1, 1.0, Color.WHITE, false)
			return [_built(bed.pictures, "plant", "plants", "grass")]
		"fence":
			YardArt.add_fence(builder, { "kind": words[1], "tint": Color.WHITE, "points": _line(words[2]) })
			return [_built(builder, "picture", "yard")]
		"block":
			var shape: Array = WorldMap.FENCE_SHAPES[words[1]]
			var ends := _line(words[2])
			builder.add_box(ends[0], ends[1], 0.0, shape[0], shape[1], Vector2.ZERO, Vector2.ZERO)
			return [_built(builder, "plain", "")]
		"boards":
			YardArt.add_boards(builder, { "tint": Color.WHITE, "along": Vector2.DOWN, "corner": Vector2.ONE * -YardArt.PANEL,
					"outline": WorldMap._rect_polygon(Rect2(Vector2.ONE * -YardArt.PANEL, Vector2.ONE * YardArt.PANEL * 2.0)) })
			return [_built(builder, "picture", "yard")]
		"pool":
			return _pool(BackyardMaker.POOLS[int(words[1])] / 2.0, words[2] == "cut", words[3] == "green")
	push_error("The library has no mesh " + called)
	return []


## Where a fence of some panels runs.
static func _line(panels: String) -> PackedVector2Array:
	var half := YardArt.PANEL * int(panels) / 2.0
	return PackedVector2Array([Vector2(-half, 0), Vector2(half, 0)])


static func _tree(species: String, number: int) -> Array[Dictionary]:
	var recipe: Dictionary = TreeKit.SPECIES[species]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([species, number])
	var tree := TreeKit.grow_as(species, Vector2.ZERO, "yard", rng)
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	TreeKit.build(tree, wood, leaves, MeshBuilder.new())
	return [_built(wood, "rough", "bark", "bark", recipe.bark), _built(leaves, "leaves", "foliage", "leaves", recipe.tint)]


static func _pool(half: Vector2, cut: bool, murky: bool) -> Array[Dictionary]:
	var corner := 0.8 if cut else 0.0
	var pool := { "middle": Vector2.ZERO, "along": Vector2.RIGHT, "half": half, "cut": corner, "murky": murky, "outline": BackyardMaker._cut_corners(half, corner),
			"around": BackyardMaker._cut_corners(half + Vector2.ONE * BackyardMaker.RIM, corner + BackyardMaker.RIM * 0.6 if cut else 0.0) }
	var rim := MeshBuilder.new()
	YardArt.add_rim(rim, pool)
	var arrays := YardArt.water_of([pool]).surface_get_arrays(0)
	var water := { "look": "pool", "picture": "", "part": "", "vertices": arrays[Mesh.ARRAY_VERTEX], "normals": arrays[Mesh.ARRAY_NORMAL], "uvs": PackedVector2Array(), "colors": PackedColorArray(),
			"pool": [half.x, half.y, corner, float(murky)] }
	water.uvs.resize(water.vertices.size())
	return [_built(rim, "picture", "yard"), water]


## What a MeshBuilder holds. With `part`, its colors are told as shares of `usual`.
static func _built(builder: MeshBuilder, look: String, picture: String, part := "", usual := Color.WHITE) -> Dictionary:
	var colors := PackedColorArray()
	for color in builder.colors:
		colors.append(Color(color.r / usual.r, color.g / usual.g, color.b / usual.b))
	return { "look": look, "picture": PICTURES.get(picture, ""), "part": part, "vertices": builder.vertices, "normals": builder.normals, "uvs": builder.uvs, "colors": colors }
