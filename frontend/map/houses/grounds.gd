class_name Grounds
extends RefCounted
## What is around a building on its own lot: parking with cars in it, fences, the posts of
## shelters, and things like dumpsters, flagpoles and playgrounds. For the places in the
## backend's buildings.json all of it is where someone put it. Other buildings get some that
## suits their kind, made up from their place and never from the run.
##
## Made-up things are only places: whether one has room is for has_room(), once the tiles
## around are read too, as with StreetFurniture.

## A parking space, as wide and deep as real ones, how wide its lines are painted, and the
## chance that a car was left in it.
const SPACE := Vector2(2.75, 5.5) * WorldMap.SCALE
const LINE := 0.07
const PARKED := 0.3
## Kind of building (WorldMap.kind_of()), or the use that the map gives it -> what may stand
## around it, as [kind of object, chance, where]. "behind" is at the wall farthest from the
## street, "front" on the lawn beside the front door, and "yard" further out behind.
const AROUND := {
	"shop": [["Dumpster", 0.7, "behind"], ["Pallets", 0.3, "behind"]],
	"depot": [["Dumpster", 0.7, "behind"], ["Pallets", 0.8, "behind"], ["Pallets", 0.5, "behind"]],
	"offices": [["Dumpster", 0.4, "behind"], ["PicnicTable", 0.25, "yard"]],
	"flats": [["Dumpster", 0.8, "behind"], ["PicnicTable", 0.3, "yard"], ["Swings", 0.2, "yard"]],
	"school": [["FlagPole", 0.95, "front"], ["Dumpster", 0.8, "behind"], ["PlaySet", 0.8, "yard"], ["Swings", 0.7, "yard"], ["PicnicTable", 0.6, "yard"]],
	"church": [["PicnicTable", 0.35, "yard"], ["PlaySet", 0.25, "yard"]],
	"civic": [["FlagPole", 0.85, "front"]],
}
## How far from a wall each stands, besides its own size, and the ways to try along it.
const FROM_WALL := { "behind": 0.35, "front": 4.5, "yard": 6.0 }
const TRIES := [0.0, 0.3, -0.3, 0.6, -0.6]
## Smaller buildings, in real square meters, get nothing.
const LEAST_AREA := 90.0
const DOOR_GAP := 2.4

## Results. Lots are { "outline", "bounds" }, and lines on them [from, to].
var lots: Array[Dictionary] = []
var lines: Array[PackedVector2Array] = []
var cars: Array[Dictionary] = []
var fences: Array[Dictionary] = []
var objects: Array[Dictionary] = []
## The ground under shelters as [line, half its width, bounds], for poles to stay off.
var under: Array[Array] = []
## Made-up objects that may turn out to have no room.
var places: Array[Dictionary] = []

var _world: WorldMap


## Everything that was put by hand. `rows` are those of a tile's `building_shapes`.
func put(world: WorldMap, rows: Array) -> void:
	_world = world
	for row: Variant in rows:
		var details := BuildingDetails.read(row)
		for ring: Array in details.get("lots", []):
			var outline := _points(ring)
			lots.append({ "outline": outline, "bounds": WorldMap._bounds_of(outline) })
		for line: Array in details.get("bays", []):
			_mark_bays(line)
		var given_fences: Dictionary = details.get("fences", {})
		for kind: String in given_fences:
			for line: Array in given_fences[kind]:
				var points := _points(line)
				fences.append({ "points": points, "kind": kind, "bounds": WorldMap._bounds_of(points) })
		for field: String in ["canopies", "pavilions"]:
			for ring: Array in details.get(field, []):
				var corners := _points(ring)
				var half := corners[0].distance_to(corners[3]) / 2.0
				var middle := PackedVector2Array([(corners[0] + corners[3]) / 2.0, (corners[1] + corners[2]) / 2.0])
				under.append([middle, half, WorldMap._bounds_of(corners).grow(1.0)])
				for spot in Shelter.posts_of(world, corners):
					objects.append(StreetObjects.object_at("ShelterPost", spot, Vector2.UP))
		var given: Dictionary = details.get("objects", {})
		for kind: String in given:
			for spot: Array in given[kind]:
				var facing := deg_to_rad(float(spot[2])) if spot.size() > 2 else 0.0
				objects.append(StreetObjects.object_at(kind, world._lon_lat(spot.slice(0, 2)), Vector2(sin(facing), -cos(facing))))
		if details.has("loading_doors"):
			var id := world.building_at(world._lon_lat(row.c))
			for door in WallTrim.doors_of(world, id, { "loading_doors": details.loading_doors }) if id >= 0 else ([] as Array[Dictionary]):
				for side: float in [-1.0, 1.0]:
					objects.append(StreetObjects.object_at("Bollard", door.at + door.out * (WallTrim.FACE + WallTrim.BOLLARD.y) + door.out.orthogonal() * side * (door.half + WallTrim.BOLLARD.x), door.out))


func _points(line: Array) -> PackedVector2Array:
	return PackedVector2Array(line.map(_world._lon_lat))


## Parking spaces side by side along a line, which cars stand with their noses at. They are
## on the right of it for someone who walks along it.
func _mark_bays(line: Array) -> void:
	var ends := _points(line)
	for i in range(1, ends.size()):
		var along := ends[i - 1].direction_to(ends[i])
		var out := Vector2(-along.y, along.x)
		var count := floori(ends[i - 1].distance_to(ends[i]) / SPACE.x + 0.01)
		for n in count + 1:
			var head := ends[i - 1] + along * n * SPACE.x
			lines.append(PackedVector2Array([head, head + out * SPACE.y]))
			if n == count:
				break
			var rng := PlaceSeed.rng([line[i - 1], n], "parking space")
			if rng.randf() >= PARKED:
				continue
			var heading := (out if rng.randf() < GarageMaker.BACKED_IN else -out).rotated(rng.randf_range(-0.04, 0.04))
			var middle := head + along * SPACE.x / 2.0 + out * SPACE.y * rng.randf_range(0.46, 0.54)
			cars.append(Cars.stand(Cars._pick(rng, GarageMaker.CARS), Color(str(Cars._pick(rng, Cars.PAINTS))), middle, heading, rng.randi()))


## Finds places round a building that nobody set by hand.
func make_up(world: WorldMap, id: int) -> void:
	_world = world
	var kind := world.kind_of(id)
	var wanted: Array = AROUND.get(kind, []) + (AROUND.civic if world.use_of(id) == "civic" else [])
	if wanted.is_empty() or world.garages.has(id) or WorldMap._area(world.buildings[id]) < LEAST_AREA * WorldMap.SCALE * WorldMap.SCALE:
		return
	var door := world.front_door(id)
	if not door.is_finite():
		return
	var front := world.on_outline(id, door)
	var back := _back_wall(id, front.out)
	for n in wanted.size():
		var rng := PlaceSeed.rng([world._place_seed(id), n], "around")
		if rng.randf() >= wanted[n][1]:
			continue
		var object: String = wanted[n][0]
		var where: String = wanted[n][2]
		var off: float = FROM_WALL[where]
		var solid: Array = StreetObjects.SOLIDS[object][0]
		for slide: float in TRIES:
			var at: Vector2
			var out: Vector2 = front.out
			if where == "front":
				at = door + out * off + out.orthogonal() * (4.0 + absf(slide) * 8.0) * (1.0 if slide >= 0.0 else -1.0)
			elif back.is_empty():
				break
			else:
				out = back.out
				# Two things at one wall stand apart.
				var along := fposmod(0.3 + 0.4 * n + slide * 0.5 + rng.randf_range(-0.06, 0.06), 1.0)
				at = (back.a as Vector2).lerp(back.b, lerpf(0.12, 0.88, along)) + out * (WallTrim.FACE + off + (solid[1].y if where == "behind" else StreetObjects.REACH[object]))
			var place := StreetObjects.object_at(object, at, out)
			place.luck = rng.randi()
			place.beside = id
			if is_clear(world, place) and places.all(func(other: Dictionary) -> bool: return other.at.distance_to(at) > other.reach + place.reach):
				places.append(place)
				break


## The longest wall that looks away from the street, { "a", "b", "out" }, or nothing.
func _back_wall(id: int, front: Vector2) -> Dictionary:
	var outline := _world.buildings[id]
	var best := 4.0
	var found := {}
	for i in outline.size():
		var a := outline[i - 1]
		var b := outline[i]
		var out := WallFinishes.way_out(a, b, outline)
		var score := a.distance_to(b) * (0.5 - 0.5 * out.dot(front))
		if score > best and not _world.is_built_up(id, (a + b) / 2.0, out):
			best = score
			found = { "a": a, "b": b, "out": out }
	return found


## True where nothing that a tile holds is in the way of all of something.
static func is_clear(world: WorldMap, place: Dictionary) -> bool:
	for solid in StreetObjects.outlines(place):
		for i in solid.size():
			for spot: Vector2 in [solid[i], (solid[i] + solid[i - 1]) / 2.0]:
				if world._near_road(spot, 0.5) or world.building_at(spot, 0.15) >= 0 or world._near_fence(spot, 0.3) or world.in_water(spot, 0.3):
					return false
	return true


## True when a made-up thing fits where it would stand.
static func has_room(world: WorldMap, place: Dictionary) -> bool:
	if not is_clear(world, place) or world._near_yard_floor(place.at, place.reach) or not world.crates_near(place.bounds).is_empty() \
			or world.near_door(place.at, DOOR_GAP + place.reach):
		return false
	for other in world.mapped_objects_near(place.bounds.grow(1.0)):
		if other.at.distance_to(place.at) < other.reach + place.reach + 0.3:
			return false
	for car: Dictionary in world._chunk_garage_cars.get(WorldMap.chunk_of(place.at), []):
		if car.bounds.intersects(place.bounds):
			return false
	# Of two too close together, the luckier stays.
	return world.furniture_places_near(place.at, place.reach + 4.0).all(func(other: Dictionary) -> bool:
		return other.luck <= place.luck or other.at.distance_to(place.at) > other.reach + place.reach + 0.3)
