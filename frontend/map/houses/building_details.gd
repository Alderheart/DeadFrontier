class_name BuildingDetails
## What is known about single buildings better than the map knows it, as picked in the
## admin menu (BuildingPage) and kept by the backend (its buildings.js). They come with
## each map tile, as { "c": [lon, lat], "type", "material", ... } with only what was picked
## or is in the backend's buildings.json, which has places made by hand.
##
## To add a detail, put it in FIELDS and in the backend's, and read it where it counts:
## from WorldMap.facts_of() if walls depend on it, or else from WorldMap.saved_details().

## What a building can be -> what the map would call that, which decides everything that
## follows from it: rooms, windows, roof, garage and yard.
const TYPES := {
	"house": { "name": "House", "class": "house", "subtype": "residential" },
	"apartments": { "name": "Apartments", "class": "apartments", "subtype": "residential" },
	"shop": { "name": "Shop", "class": "retail", "subtype": "commercial" },
	"office": { "name": "Offices", "class": "office", "subtype": "commercial" },
	"school": { "name": "School", "class": "school", "subtype": "education" },
	"church": { "name": "Church", "class": "church", "subtype": "religious" },
	"warehouse": { "name": "Warehouse", "class": "warehouse", "subtype": "industrial" },
	"hospital": { "name": "Hospital", "class": "hospital", "subtype": "medical", "medical": "hospital" },
	"clinic": { "name": "Clinic", "class": "clinic", "subtype": "medical", "medical": "clinic" },
	"garage": { "name": "Garage", "class": "garage", "subtype": "outbuilding" },
	"shed": { "name": "Shed", "class": "shed", "subtype": "outbuilding" },
}
## The type for each layout of WorldMap.kind_of().
const TYPE_OF_KIND := { "house": "house", "flats": "apartments", "shop": "shop", "offices": "office", "school": "school", "church": "church", "depot": "warehouse" }
## What a building can be made of outside -> its WallFinishes.Kind.
const MATERIALS := {
	"siding": { "name": "Siding", "kind": WallFinishes.Kind.SIDING },
	"brick": { "name": "Brick", "kind": WallFinishes.Kind.BRICK },
	"stucco": { "name": "Stucco", "kind": WallFinishes.Kind.STUCCO },
	"blocks": { "name": "Blocks", "kind": WallFinishes.Kind.BLOCKS },
}
## The colors that any of those can have, instead of one that the game picks.
const PAINTS := {
	"white": { "name": "White", "color": Color("d9d6cc") },
	"cream": { "name": "Cream", "color": Color("d3c9ad") },
	"tan": { "name": "Tan", "color": Color("bfae92") },
	"yellow": { "name": "Yellow", "color": Color("c9b56f") },
	"gray": { "name": "Gray", "color": Color("9d9f9d") },
	"blue": { "name": "Blue", "color": Color("6f8a99") },
	"green": { "name": "Green", "color": Color("7d9a90") },
	"red": { "name": "Red", "color": Color("9c4437") },
	"brown": { "name": "Brown", "color": Color("7a5a45") },
}
## How many floors a building has.
const FLOORS := {
	"one": { "name": "One", "count": 1 },
	"two": { "name": "Two", "count": 2 },
	"three": { "name": "Three", "count": 3 },
	"four": { "name": "Four", "count": 4 },
	"five": { "name": "Five", "count": 5 },
	"six": { "name": "Six", "count": 6 },
	"seven": { "name": "Seven", "count": 7 },
	"eight": { "name": "Eight", "count": 8 },
	"nine": { "name": "Nine", "count": 9 },
	"ten": { "name": "Ten", "count": 10 },
	"twelve": { "name": "12", "count": 12 },
	"fifteen": { "name": "15", "count": 15 },
	"twenty": { "name": "20", "count": 20 },
	"thirty": { "name": "30", "count": 30 },
	"forty": { "name": "40", "count": 40 },
	"fifty": { "name": "50", "count": 50 },
	"seventy": { "name": "70", "count": 70 },
	"hundred": { "name": "100", "count": 100 },
}
## A house can be kept from getting a made-up garage and driveway.
const GARAGES := {
	"none": { "name": "None" },
}
## What the map calls a facade -> the closest of those. Glass has none.
const MATERIAL_OF_FACADE := {
	"brick": "brick", "wood": "siding", "timber_framing": "siding", "plastic": "siding", "metal": "siding",
	"plaster": "stucco", "clay": "stucco", "concrete": "blocks", "cement_block": "blocks", "stone": "blocks",
}
## How wide the way from the street to the front door is, in real meters.
const WALKWAYS := {
	"none": { "name": "None", "width": 0.0 },
	"narrow": { "name": "Narrow", "width": 1.2 },
	"wide": { "name": "Wide", "width": 3.6 },
}
## What leads up to the front door, how many columns stand before it with a gable on them
## (see Porch), and the color of the spire on the roof (see Steeple).
const STEPS := {
	"none": { "name": "None" },
	"brick": { "name": "Brick" },
	"concrete": { "name": "Concrete" },
}
const COLUMNS := {
	"none": { "name": "None", "count": 0 },
	"two": { "name": "Two", "count": 2 },
	"four": { "name": "Four", "count": 4 },
	"six": { "name": "Six", "count": 6 },
	"glass": { "name": "Two, with a glass gable", "count": 2 },
}
const STEEPLES := {
	"none": { "name": "None", "color": Color.TRANSPARENT },
	"green": { "name": "Green spire", "color": Color("6f9a86") },
	"gray": { "name": "Gray spire", "color": Color("5d636b") },
	"white": { "name": "White spire", "color": Color("d6d2c6") },
}
const WINDOWS := {
	"none": { "name": "None" },
	"plain": { "name": "Plain" },
	"stained": { "name": "Stained glass" },
	"front": { "name": "Stained glass in front" },
	"arched": { "name": "Arched" },
	"office": { "name": "Tall office windows" },
}
const WINDOW_SIDES := {
	"all": { "name": "On all sides" },
	"front": { "name": "Only in front" },
}
## What a building on a shopping street has in front (see Frontage): big shop windows in a
## frame of one color with a board for a sign over them, a roof over the sidewalk, which
## slopes or hangs flat on rods, and a cornice along the top of the wall.
const SHOPFRONTS := {
	"none": { "name": "None" },
	"black": { "name": "Black", "color": Color("2b2c2f") },
	"white": { "name": "White", "color": Color("d2cec2") },
	"brown": { "name": "Brown", "color": Color("5b4230") },
	"blue": { "name": "Blue", "color": Color("34507a") },
	"green": { "name": "Green", "color": Color("3a6b61") },
	"red": { "name": "Red", "color": Color("8a352c") },
}
const AWNINGS := {
	"none": { "name": "None" },
	"black": { "name": "Black", "color": Color("2f3134") },
	"white": { "name": "White", "color": Color("cfccc2") },
	"blue": { "name": "Blue", "color": Color("3f74a8") },
	"green": { "name": "Green", "color": Color("4d7a5c") },
	"red": { "name": "Red", "color": Color("94392f") },
	"flat": { "name": "Flat, on rods", "color": Color("3a3634") },
}
const CORNICES := {
	"none": { "name": "None" },
	"brick": { "name": "Brick" },
	"stone": { "name": "White stone" },
}
## Stone or lighter brick in a band over the windows and round each of them, or only a strip
## of metal along a flat roof (see WallTrim).
const TRIMS := {
	"none": { "name": "None" },
	"stone": { "name": "White stone", "color": Color("cfcabd") },
	"tan": { "name": "Tan brick", "color": Color("b98d62") },
	"edge": { "name": "White roof edge", "color": Color("d9dbd8") },
}
const ROOF_UNITS := {
	"none": { "name": "None" },
	"some": { "name": "Air conditioners" },
}
## How worn a building is, and what is missing from it (see Decay).
const WEARS := {
	"kept": { "name": "Well kept" },
	"worn": { "name": "Worn" },
	"damaged": { "name": "Damaged" },
	"ruined": { "name": "Ruined" },
}
## What houses and flats have on the outside (see HouseTrim).
const CHIMNEYS := {
	"none": { "name": "None" },
	"brick": { "name": "Brick", "color": Color("8a4f3d") },
	"stone": { "name": "Stone", "color": Color("8d8a82") },
}
const SHUTTERS := {
	"none": { "name": "None" },
	"black": { "name": "Black", "color": Color("2c2e31") },
	"white": { "name": "White", "color": Color("d0cdc2") },
	"green": { "name": "Green", "color": Color("39584a") },
	"blue": { "name": "Blue", "color": Color("3d5673") },
	"red": { "name": "Red", "color": Color("7c332b") },
	"brown": { "name": "Brown", "color": Color("5a4131") },
}
const GUTTERS := {
	"none": { "name": "None" },
	"white": { "name": "White", "color": Color("cfcdc4") },
	"brown": { "name": "Brown", "color": Color("4f3e33") },
}
const FIRE_ESCAPES := {
	"none": { "name": "None" },
	"iron": { "name": "Iron stairs" },
}
const WINDOW_UNITS := {
	"none": { "name": "None" },
	"some": { "name": "Air conditioners" },
}
## How high the main room of a building of one floor is, in world units. The rooms behind it
## keep ceilings of the usual height.
const CEILINGS := {
	"usual": { "name": "Usual", "height": MapChunk.WALL_HEIGHT },
	"high": { "name": "High", "height": 6.6 },
}
## Every detail, in the order of the admin menu -> what it can be, and whether walls or the
## ground around them depend on it. Those that do are the same for everyone in a game, and
## show only in the next one. A "spot" is a point, [lon, lat], and "lines" are paths or
## sidewalks that the map lacks, each a list of points. A "ring" goes around a building that
## the map lacks, or around a part of one that is really several. Each part then names the
## map's building by a "place" in it, which goes. "spots" are the power poles near it, with
## and without transformers (see PowerLines). A "flag" is on those that the backend's
## buildings.json has: they are as they should be, so Decorations adds nothing to them.
##
## The rest are for what is around a building or on its walls. "loading_doors" and
## "service_doors" are spots on them (see WallTrim). "rings" are several rings: roofs on
## posts, flat or sloping (see Shelter), and lots paved for cars, where "bays" are the lines
## that parking spaces begin at. "fences" has lines under each kind of fence, and "objects"
## spots under each kind of thing, with the way it faces in degrees as a third number (see
## Grounds). "gone" is a flag for a building that the map still has and the real place does
## not. The admin menu has none of these.
const FIELDS := {
	"material": { "values": MATERIALS, "shapes": false },
	"type": { "values": TYPES, "shapes": true },
	"color": { "values": PAINTS, "shapes": false },
	"floors": { "values": FLOORS, "shapes": true },
	"garage": { "values": GARAGES, "shapes": true },
	"ceiling": { "values": CEILINGS, "shapes": true },
	"door": { "spot": true, "shapes": true },
	"walkway": { "values": WALKWAYS, "shapes": true },
	"steps": { "values": STEPS, "shapes": true },
	"columns": { "values": COLUMNS, "shapes": true },
	"steeple": { "values": STEEPLES, "shapes": true },
	"windows": { "values": WINDOWS, "shapes": true },
	"window_sides": { "values": WINDOW_SIDES, "shapes": true },
	"shopfront": { "values": SHOPFRONTS, "shapes": true },
	"awning": { "values": AWNINGS, "shapes": true },
	"cornice": { "values": CORNICES, "shapes": true },
	"trim": { "values": TRIMS, "shapes": true },
	"roof_units": { "values": ROOF_UNITS, "shapes": true },
	"wear": { "values": WEARS, "shapes": true },
	"chimney": { "values": CHIMNEYS, "shapes": true },
	"shutters": { "values": SHUTTERS, "shapes": true },
	"gutters": { "values": GUTTERS, "shapes": true },
	"fire_escape": { "values": FIRE_ESCAPES, "shapes": true },
	"window_units": { "values": WINDOW_UNITS, "shapes": true },
	"loading_doors": { "spots": true, "shapes": true },
	"service_doors": { "spots": true, "shapes": true },
	"canopies": { "rings": true, "shapes": true },
	"pavilions": { "rings": true, "shapes": true },
	"lots": { "rings": true, "shapes": true },
	"bays": { "lines": true, "shapes": true },
	"fences": { "lines_of": WorldMap.FENCE_SHAPES, "shapes": true },
	"objects": { "things": StreetObjects.AROUND_BUILDINGS, "shapes": true },
	"gone": { "flag": true, "shapes": true },
	"paths": { "lines": true, "shapes": true },
	"sidewalks": { "lines": true, "shapes": true },
	"outline": { "ring": true, "shapes": true },
	"poles": { "spots": true, "shapes": true },
	"transformers": { "spots": true, "shapes": true },
	"part_of": { "place": true, "shapes": true },
	"by_hand": { "flag": true, "shapes": true },
}


## What a building is now, by the map or by what was picked.
static func type_of(world: WorldMap, id: int) -> String:
	var facts := world.facts_of(id)
	if not facts.type.is_empty():
		return facts.type
	if not facts.medical.is_empty():
		return facts.medical
	var kind := world.kind_of(id)
	return TYPE_OF_KIND.get(kind, "garage" if world.garages.has(id) else "shed")


## What it is made of outside, by what was picked, the map, or else its type and place.
static func material_of(world: WorldMap, id: int) -> String:
	var kind: WallFinishes.Kind = WallFinishes.outside_of(world, id).kind
	return MATERIALS.keys().filter(func(material: String) -> bool: return MATERIALS[material].kind == kind)[0]


## A row of the backend's with only the details this build knows, or nothing.
static func read(row: Variant) -> Dictionary:
	var details := {}
	for field: String in FIELDS:
		if row is Dictionary and row.has(field) and _allows(FIELDS[field], row[field]):
			details[field] = row[field]
	return details


static func _allows(field: Dictionary, value: Variant) -> bool:
	if field.has("spot") or field.has("place"):
		return _is_spot(value)
	if field.has("flag"):
		return value is bool
	if field.has("lines"):
		return _are_lines(value, 2)
	if field.has("rings"):
		return _are_lines(value, 4)
	if field.has("lines_of"):
		return value is Dictionary and value.keys().all(func(kind: Variant) -> bool: return field.lines_of.has(kind) and _are_lines(value[kind], 2))
	if field.has("things"):
		return value is Dictionary and value.keys().all(func(kind: Variant) -> bool: return kind in field.things and value[kind] is Array \
				and value[kind].all(func(spot: Variant) -> bool: return spot is Array and spot.size() in [2, 3] and _is_spot(spot.slice(0, 2)) and (spot.size() == 2 or spot[2] is float or spot[2] is int)))
	if field.has("spots"):
		return value is Array and value.all(_is_spot)
	if field.has("ring"):
		return value is Array and value.size() >= 3 and value.all(_is_spot)
	return value is String and field.values.has(value)


static func _are_lines(value: Variant, corners: int) -> bool:
	return value is Array and value.all(func(line: Variant) -> bool: return line is Array and line.size() >= corners and line.all(_is_spot))


static func _is_spot(value: Variant) -> bool:
	return value is Array and value.size() == 2 and value.all(func(degrees: Variant) -> bool: return degrees is float or degrees is int)
