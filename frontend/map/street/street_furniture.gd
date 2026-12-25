class_name StreetFurniture
extends RefCounted
## Benches along city streets and trash cans at their intersections. Unlike what
## StreetObjects places, these are made up, because the map has few of either.
## Which places get one comes from PlaceSeed, so they stay put.
##
## 1. Only in a city: where shops, offices, flats and the like stand close to the
##    street, not houses (_in_city). A bench also needs a sidewalk beside it.
## 2. Only now and then: see BENCH_CHANCE and CAN_CHANCE. An intersection that
##    gets trash cans has one, or two at different corners.
## 3. They stand in the strip between the kerb and the sidewalk, or where that would be. A bench has its
##    back to the cars. A trash can stands just past the end of a crosswalk.
## 4. They keep clear of everything else, and of doors (has_room). Trees and
##    plants come later and keep clear of them.

const STREETS := ["minor", "tertiary", "secondary", "primary"]
## One place for a bench every this many world units of street, and the chance
## that it has one, if there is room.
const BENCH_SPACING := 80.0
const BENCH_CHANCE := 0.5
## The chance that a city intersection has a trash can, and then a second.
const CAN_CHANCE := 0.3
const SECOND_CAN_CHANCE := 0.3
## How far a trash can stands from the kerb of the street that is crossed there.
const PAST_CROSSING := 0.4 + StreetObjects.CROSSING_DEPTH + 1.0
## A city street has a building that is no house this close, and this many within
## a wider circle. World units.
const CITY_FRONT := 30.0
const CITY_AROUND := WorldMap.CHUNK_MARGIN # further away may not be read yet
const CITY_BUILDINGS := 2
## Real square meters. Smaller ones are sheds and kiosks.
const CITY_AREA := 60.0
const SIDEWALK_REACH := 2.6
const DOOR_GAP := 2.8
## Made-up ones keep this far from each other, and a bench from a mapped one.
const APART := 9.0
const BENCHES_APART := 40.0


# --- Placing ---

## Places in a tile that may get something, as StreetObjects.object_at() makes
## them, plus "luck". `ways` are the paths and driveways in the tile, each as
## [points, half width, bounds]. Whether there is room is for has_room(), once the tiles
## around are read too, but this already moves aside for what the tile itself holds.
static func places(streets: Array[Dictionary], mapped: StreetObjects, ways: Array[Array], tile_rect: Rect2, budget: FrameBudget = null) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	# Cell -> numbers of the ways that reach into it. A city tile has thousands.
	var way_grid := {}
	for i in ways.size():
		SidewalkMaker._file(way_grid, i, ways[i][2].position, ways[i][2].end)
		if budget:
			await budget.check()
	for street in streets:
		if budget:
			await budget.check()
		if not STREETS.has(street.kind) or not street.level.is_empty():
			continue
		for spot in PlaceSeed.along(street, BENCH_SPACING, "benches"):
			var rng := PlaceSeed.rng(spot.place, "bench")
			if rng.randf() >= BENCH_CHANCE:
				continue
			var out: Vector2 = spot.along.orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
			var kerb: Vector2 = spot.at + out * (street.half + StreetObjects.KERB_GAP.Bench)
			var tries: Array[Array] = []
			for step: float in [0.0, 4.0, -4.0, 8.0, -8.0]:
				tries.append([kerb + spot.along * step, out])
			_add(found, "Bench", tries, mapped, ways, way_grid, rng)
	for junction in mapped.junctions():
		if budget:
			await budget.check()
		if junction.streets < 3:
			continue
		var rng := PlaceSeed.rng(junction.key, "trash cans")
		if rng.randf() >= CAN_CHANCE:
			continue
		var arms: Array = junction.arms.filter(func(arm: Dictionary) -> bool: return STREETS.has(arm.road.kind))
		if arms.is_empty():
			continue
		var first := rng.randi() % arms.size()
		var first_side := 1.0 if rng.randf() < 0.5 else -1.0
		var tries: Array[Array] = []
		for n in arms.size():
			var arm: Dictionary = arms[(first + n) % arms.size()]
			for side: float in [first_side, -first_side]:
				var out: Vector2 = arm.along.orthogonal() * side
				var spot: Vector2 = junction.at + arm.along * (mapped.widest_across(junction, arm) + PAST_CROSSING) \
						+ out * (arm.road.half + StreetObjects.KERB_GAP.TrashCan)
				for step: float in [0.0, 1.5, 3.0]:
					tries.append([spot + arm.along * step, out])
		var second := rng.randf() < SECOND_CAN_CHANCE
		if _add(found, "TrashCan", tries, mapped, ways, way_grid, rng) and second:
			var at: Vector2 = found[-1].at
			tries = tries.filter(func(spot: Array) -> bool: return spot[0].distance_to(at) > APART)
			_add(found, "TrashCan", tries, mapped, ways, way_grid, rng)
	# Tiles overlap at the edges. Each keeps its own.
	return found.filter(func(place: Dictionary) -> bool: return tile_rect.has_point(place.at))


## Adds something at the first of the spots given, as [at, front], that is clear.
static func _add(to: Array[Dictionary], kind: String, tries: Array[Array], mapped: StreetObjects, ways: Array[Array], way_grid: Dictionary, rng: RandomNumberGenerator) -> bool:
	var reach: float = StreetObjects.REACH[kind]
	for spot in tries:
		var at: Vector2 = spot[0]
		if not mapped.is_off_roads(at, reach + 0.2) or not mapped.is_apart(at, reach + 0.3) or Array(SidewalkMaker._near(way_grid, Rect2(at, Vector2.ZERO))).any(func(n: int) -> bool:
				var way := ways[n]
				return way[2].has_point(at) and WorldMap._distance_to_line(at, way[0]) < way[1] + reach):
			continue
		var object := StreetObjects.object_at(kind, at, spot[1])
		object.luck = rng.randi()
		to.append(object)
		return true
	return false


## True when something fits where it would stand.
static func has_room(world: WorldMap, place: Dictionary) -> bool:
	if place.has("beside"):
		return Grounds.has_room(world, place) # it belongs to a building
	var at: Vector2 = place.at
	# Of places too close together, the luckiest stays.
	for other in world.furniture_places_near(at, BENCHES_APART):
		var gap := BENCHES_APART if other.kind == "Bench" and place.kind == "Bench" else APART
		if other.luck > place.luck and other.at.distance_to(at) < gap:
			return false
	for other in world.mapped_objects_near(Rect2(at, Vector2.ZERO).grow(BENCHES_APART)):
		var gap: float = BENCHES_APART if place.kind == "Bench" and other.kind in ["Bench", "BusShelter"] else other.reach + place.reach + 0.6
		if other.at.distance_to(at) < gap:
			return false
	if world.building_at(at, StreetObjects.WALL_GAP[place.kind]) >= 0 or world.in_water(at, place.reach):
		return false
	if place.kind == "Bench" and not world.on_sidewalk(at, SIDEWALK_REACH):
		return false
	# A bend can leave an end of a bench on a road or a path.
	for solid in StreetObjects.outlines(place):
		for corner in solid:
			if world._near_road(corner, 0.15):
				return false
	if world._near_fence(at, place.reach) or world._near_yard_floor(at, place.reach) or world._near_mapped_tree(at, place.reach + 1.0) \
			or not world.crates_near(place.bounds).is_empty():
		return false
	return _in_city(world, at) and not world.near_door(at, DOOR_GAP)


static func _in_city(world: WorldMap, at: Vector2) -> bool:
	var count := 0
	var in_front := false
	for id in world.buildings_near(Rect2(at, Vector2.ZERO).grow(CITY_AROUND)):
		var away := WorldMap._distance_to_outline(at, world.buildings[id])
		if away > CITY_AROUND or WorldMap._area(world.buildings[id]) < CITY_AREA * WorldMap.SCALE * WorldMap.SCALE:
			continue
		if world.is_house(id) or world.use_of(id) in ["outbuilding", "agricultural"]:
			continue
		count += 1
		in_front = in_front or away < CITY_FRONT
	return in_front and count >= CITY_BUILDINGS
