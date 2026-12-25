class_name Decorations
## What buildings have on the outside where nobody set it by hand: shop fronts, awnings,
## cornices, windows, steeples, loading doors, stone bands, roof units, chimneys, shutters,
## gutters, fire escapes, and porches with steps and columns. It depends on what kind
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
const OFFICE_WINDOWS := ["plain", "plain", "office"]
const OFFICE_TRIMS := ["none", "none", "stone", "tan"]
const SCHOOL_TRIMS := ["none", "stone", "tan"]
const DEPOT_TRIMS := ["none", "edge", "edge"]
## Flat roofs of more than this many square meters have air conditioners.
const UNITS_FROM := 220.0
## Warehouses have a door for trucks for about this much of their front, up to so many. World units.
const LOADING_EVERY := 9.0
const LOADING_FROM_CORNER := 3.0
const MOST_LOADING := 4
const OFFICE_CORNICES := ["stone", "none", "none"]
const SCHOOL_CORNICES := ["brick", "stone", "none"]
const FLATS_CORNICES := ["brick", "stone", "none", "none"]
## Columns before the front door of churches and of public buildings.
const CHURCH_COLUMNS := ["four", "two", "none", "none", "none"]
const CIVIC_COLUMNS := ["six", "four", "four", "glass", "none", "none"]
## What houses and flats have (see HouseTrim). Shutters go with siding and brick.
const CHIMNEYS := ["brick", "brick", "brick", "stone", "none", "none", "none"]
const SHUTTERS := 0.4
const SHUTTER_COLORS := ["black", "black", "white", "green", "blue", "red", "brown"]
const GUTTERS := ["white", "white", "white", "brown", "none"]
const FIRE_ESCAPE := { "flats": 0.7, "shop": 0.45, "offices": 0.3 }
const WINDOW_UNITS := { "house": 0.3, "flats": 0.8, "shop": 0.35 }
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
	var units := "some" if area > UNITS_FROM else "none"
	var kind := world.kind_of(id)
	var more := {}
	if kind in FIRE_ESCAPE and world.floors_of(id) > 1 and _luck(place_seed, "has fire escape") < FIRE_ESCAPE[kind]:
		more.fire_escape = "iron"
	if kind in WINDOW_UNITS and _luck(place_seed, "has window units") < WINDOW_UNITS[kind]:
		more.window_units = "some"
	return _by_kind(world, id, kind, place_seed, area, units).merged(more)


static func _by_kind(world: WorldMap, id: int, kind: String, place_seed: int, area: float, units: String) -> Dictionary:
	match kind:
		"house":
			return { "chimney": _one(place_seed, "chimney", CHIMNEYS), "gutters": _one(place_seed, "gutters", GUTTERS),
					"shutters": _one(place_seed, "shutters", SHUTTER_COLORS) if _luck(place_seed, "has shutters") < SHUTTERS else "none" }
		"shop":
			var look := { "roof_units": units, "shopfront": _one(place_seed, "shopfront", SHOPFRONT_COLORS) if _luck(place_seed, "has shopfront") < SHOPFRONT else "none" }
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
			return { "windows": _one(place_seed, "windows", OFFICE_WINDOWS), "cornice": _one(place_seed, "cornice", OFFICE_CORNICES), "trim": _one(place_seed, "trim", OFFICE_TRIMS), "roof_units": units }
		"school":
			return { "windows": "plain", "cornice": _one(place_seed, "cornice", SCHOOL_CORNICES), "trim": _one(place_seed, "trim", SCHOOL_TRIMS), "roof_units": units }
		"flats":
			return { "cornice": _one(place_seed, "cornice", FLATS_CORNICES), "roof_units": units, "gutters": _one(place_seed, "gutters", GUTTERS) }
		"depot":
			return { "loading_doors": _loading_doors(world, id, place_seed), "trim": _one(place_seed, "trim", DEPOT_TRIMS), "roof_units": units }
	return {}


## Big doors along the wall that the front door is in, evenly spaced and clear of it.
static func _loading_doors(world: WorldMap, id: int, place_seed: int) -> Array:
	var spots := []
	for front in Frontage.fronts_of(world, id):
		if front.doors.is_empty():
			continue
		var room: float = front.length - LOADING_FROM_CORNER * 2.0
		var count := mini(floori(room / LOADING_EVERY) + 1, posmod(hash([place_seed, "loading doors"]), MOST_LOADING) + 1) if room > 0.0 else 0
		for i in count:
			var at: float = LOADING_FROM_CORNER + room * (i + 0.5) / count
			if front.doors.all(func(door: Vector2) -> bool: return absf(at - (door.x + door.y) / 2.0) > (door.y - door.x + WallTrim.LOADING.x) / 2.0 + 0.6):
				spots.append(world._lon_lat_of(front.a + (front.a as Vector2).direction_to(front.b) * at))
	return spots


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
