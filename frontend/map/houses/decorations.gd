class_name Decorations
## What buildings have on the outside where nobody set it by hand: shop fronts, awnings,
## cornices, windows, steeples, and porches with steps and columns. It depends on what kind
## of building it is and on its place, never on the run. Change a number here to change
## every building on the map. What was picked for a building (BuildingDetails) counts first,
## and those in the backend's buildings.json get nothing from here.
##
## WorldMap.look_of() puts the two together.

## How common each thing is, by kind of building (WorldMap.kind_of()), or by the use that the
## map gives it. A list has one pick in each entry, so more than once is more likely.
const SHOPFRONT := 0.85
const SHOPFRONT_COLORS := ["black", "black", "white", "white", "brown", "blue", "green", "red"]
const AWNING := 0.55
const AWNING_COLORS := ["black", "black", "white", "blue", "green", "red", "flat", "flat"]
const SHOP_CORNICES := ["brick", "brick", "stone", "none", "none"]
const SHOP_WINDOWS := ["plain", "plain", "arched"]
## Above this many square meters it is a supermarket or the like, which has none of the
## things of an old main street but its shop windows.
const BIG_SHOP := 1400.0
const STEEPLE := 0.55
const STEEPLE_COLORS := ["white", "white", "gray", "green"]
const CHURCH_WINDOWS := ["stained", "stained", "stained", "plain"]
const OFFICE_CORNICES := ["stone", "none", "none"]
const SCHOOL_CORNICES := ["brick", "stone", "none"]
const FLATS_CORNICES := ["brick", "stone", "none", "none"]
## Columns before the front door of churches and of public buildings.
const CHURCH_COLUMNS := ["four", "two", "none", "none", "none"]
const CIVIC_COLUMNS := ["six", "four", "four", "none", "none"]
const PORCH_STEPS := ["brick", "concrete"]
## The uses that get a porch: what the map calls it -> which columns.
const PORCHES := { "religious": CHURCH_COLUMNS, "civic": CIVIC_COLUMNS, "education": CIVIC_COLUMNS }
## A wall narrower than this many real meters gets no columns, and only wider ones six.
const COLUMNS_FROM := 9.0
const SIX_FROM := 20.0


## All but the porch.
static func of(world: WorldMap, id: int) -> Dictionary:
	var place_seed := world._place_seed(id)
	var area := WorldMap._area(world.buildings[id]) / (WorldMap.SCALE * WorldMap.SCALE)
	match world.kind_of(id):
		"shop":
			var look := { "shopfront": _one(place_seed, "shopfront", SHOPFRONT_COLORS) if _luck(place_seed, "has shopfront") < SHOPFRONT else "none" }
			if area < BIG_SHOP:
				look.cornice = _one(place_seed, "cornice", SHOP_CORNICES)
				if look.shopfront != "none" and _luck(place_seed, "has awning") < AWNING:
					look.awning = _one(place_seed, "awning", AWNING_COLORS)
				if world.floors_of(id) > 1:
					look.windows = _one(place_seed, "windows", SHOP_WINDOWS)
			return look
		"church":
			return { "windows": _one(place_seed, "windows", CHURCH_WINDOWS),
					"steeple": _one(place_seed, "steeple", STEEPLE_COLORS) if _luck(place_seed, "has steeple") < STEEPLE else "none" }
		"offices":
			return { "windows": "plain", "cornice": _one(place_seed, "cornice", OFFICE_CORNICES) }
		"school":
			return { "windows": "plain", "cornice": _one(place_seed, "cornice", SCHOOL_CORNICES) }
		"flats":
			return { "cornice": _one(place_seed, "cornice", FLATS_CORNICES) }
	return {}


## The porch of a church or public building, with its door and a walkway to it, or nothing.
## Asked for while its tile is read, as walkways and gardens have to know.
static func porch_of(world: WorldMap, id: int) -> Dictionary:
	var use: String = world.use_of(id)
	if not PORCHES.has(use) or world.garages.has(id) or not world.kind_of(id) in ["church", "offices", "school"]:
		return {}
	var door := world.front_door(id)
	if not door.is_finite():
		return {}
	var place_seed := world._place_seed(id)
	var on_wall := world.on_outline(id, door)
	var outline := world.buildings[id]
	var wide := outline[on_wall.edge].distance_to(outline[on_wall.edge - 1]) / WorldMap.SCALE
	var columns := _one(place_seed, "columns", PORCHES[use])
	if wide < COLUMNS_FROM:
		columns = "none"
	elif columns == "six" and wide < SIX_FROM:
		columns = "four"
	return { "door": world._lon_lat_of(door), "columns": columns, "steps": _one(place_seed, "steps", PORCH_STEPS),
			"walkway": "wide" if columns != "none" else "narrow" }


static func _one(place_seed: int, what: String, choices: Array) -> String:
	return choices[posmod(hash([place_seed, what]), choices.size())]


static func _luck(place_seed: int, what: String) -> float:
	return posmod(hash([place_seed, what]), 1000) / 1000.0
