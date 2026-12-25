class_name Cars
extends RefCounted
## Broken-down cars, scattered over the streets. These are made up, not from the
## map data. Where they stand and what they look like comes from PlaceSeed, so a
## place has the same cars in every run, wherever the run started.
##
## A car always lies wholly on its road, clear of crosswalks and walls. Trees,
## signs and sidewalks stand beside the road, so nothing has to make room for it.

## Mesh in map/street/cars.glb -> how common it is, in percent. After what was
## registered in the US in 2025: 40% SUVs, 33% cars, 21% pickups and 5% vans.
## Sports cars are a guess out of the cars' share. Two in five of the kinds that
## have a crashed model are crashed.
const KINDS := {
	"SUV": 24, "CrashedSUV": 16, "Sedan": 18, "CrashedSedan": 12, "Pickup": 13, "CrashedPickup": 8,
	"Minivan": 5, "SportsCar": 4,
}
## What people and bullets bump into, as [middle, half size, height] in the car's
## own space, seen from above: -Y is its front. The first is its footprint. Shots
## pass over a hood or a truck's bed, but not through the cabin.
const SOLIDS := {
	"Sedan": [[Vector2.ZERO, Vector2(1.2, 3.05), 1.1], [Vector2(0, 0.45), Vector2(1.0, 1.5), 1.75]],
	"Pickup": [[Vector2.ZERO, Vector2(1.3, 3.5), 1.35], [Vector2(0, -0.35), Vector2(1.1, 1.05), 2.2]],
	"CrashedSedan": [[Vector2(0, 0.1), Vector2(1.25, 2.95), 1.1], [Vector2(0, 0.45), Vector2(1.0, 1.5), 1.75]],
	"CrashedPickup": [[Vector2(0, 0.4), Vector2(1.35, 3.55), 1.35], [Vector2(0, -0.35), Vector2(1.1, 1.05), 2.2]],
	"SUV": [[Vector2.ZERO, Vector2(1.3, 3.1), 1.3], [Vector2(0, 0.85), Vector2(1.05, 2.0), 2.15]],
	# With its open door.
	"CrashedSUV": [[Vector2(-0.35, 0.1), Vector2(1.65, 3.0), 1.3], [Vector2(0, 0.85), Vector2(1.05, 2.0), 2.15]],
	"Minivan": [[Vector2.ZERO, Vector2(1.3, 3.3), 1.2], [Vector2(0, 0.95), Vector2(1.05, 2.15), 2.1]],
	"SportsCar": [[Vector2.ZERO, Vector2(1.25, 3.0), 0.95], [Vector2(0, 0.5), Vector2(0.85, 1.0), 1.5]],
}
## Paint -> how common it is, after what is really on the road: mostly white,
## black and greys, then blue and red. A little faded, as they have stood a while.
const PAINTS := {
	"e6e4dc": 24, "434548": 20, "93958f": 18, "bfc1bd": 14, # white, black, grey, silver
	"4a6f9c": 7, "374d6e": 4, "a83a34": 6, "7a3032": 3, # blue, navy, red, maroon
	"4f6652": 2, "b0a186": 2, "765842": 1, "c08040": 1, # green, beige, brown, orange
}
## One place for a car every this many world units of road, and the chance that
## it has one.
const SPACING := 40.0
const CHANCE := 0.575
## The chance that a car that is not crashed was pulled over to the kerb.
const PULLED_OVER := 0.45
## Most a car stopped in its lane, and a crashed one, is turned from the road's way.
const SKEW := 0.3
const CRASHED_SKEW := 1.5
## How far a car stays inside its road's edge, from walls and from other cars.
const EDGE_GAP := 0.25
const WALL_GAP := 1.8
const CAR_GAP := 9.0

static var _parts := {}


# --- Placing ---

## Cars that may stand on a tile's streets (see WorldMap.add_tile()), as { "kind",
## "at", "turn", "color", "outline", "bounds", "luck" }. `turn` is the car's
## rotation.y. Whether there is room is for has_room(), once the tiles around
## are read too.
static func places(streets: Array[Dictionary], tile_rect: Rect2) -> Array[Dictionary]:
	var cars: Array[Dictionary] = []
	for street in streets:
		if street.level == "tunnel":
			continue
		for found in PlaceSeed.along(street, SPACING, "cars"):
			var rng := PlaceSeed.rng(found.place, "car")
			if rng.randf() >= CHANCE:
				continue
			var car := _stop(rng, found.at, found.along, street.half, street.oneway)
			if tile_rect.has_point(car.at):
				cars.append(car)
	return cars


## Picks a car and how it came to a stop, on a street `half` wide to each side.
static func _stop(rng: RandomNumberGenerator, on: Vector2, along: Vector2, half: float, oneway: int) -> Dictionary:
	var kind: String = _pick(rng, KINDS)
	var color := Color(str(_pick(rng, PAINTS)))
	var way := 1.0 if rng.randf() < 0.5 else -1.0
	var heading := along * (float(oneway) if oneway != 0 else way)
	var size: Vector2 = SOLIDS[kind][0][1]
	var skew := 0.0
	var aside := 0.0 # to the right of the road's middle
	if kind.begins_with("Crashed"):
		skew = rng.randf_range(-CRASHED_SKEW, CRASHED_SKEW)
		aside = rng.randf_range(-half, half)
	elif rng.randf() < PULLED_OVER:
		skew = rng.randf_range(-0.06, 0.06)
		aside = half
	else:
		skew = rng.randf_range(-SKEW, SKEW)
		aside = half * rng.randf_range(0.2, 0.6)
	# Its corners stay on the road, however it is turned.
	var reach := maxf(0.0, half - EDGE_GAP - absf(sin(skew)) * size.y - cos(skew) * size.x)
	var turned := heading.rotated(skew)
	return stand(kind, color, on + Vector2(-heading.y, heading.x) * clampf(aside, -reach, reach), turned, rng.randi())


## A car with its footprint's middle at `middle`, facing `heading`.
static func stand(kind: String, color: Color, middle: Vector2, heading: Vector2, luck: int) -> Dictionary:
	var car := { "kind": kind, "color": color, "turn": atan2(-heading.x, -heading.y), "luck": luck }
	var solid: Array = SOLIDS[kind][0]
	# The footprint is not always centred on the car.
	car.at = middle - (solid[0] as Vector2).rotated(-car.turn)
	var outline := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		outline.append(car.at + (solid[0] + solid[1] * corner).rotated(-car.turn))
	car.outline = outline
	car.bounds = WorldMap._bounds_of(outline)
	return car


static func _pick(rng: RandomNumberGenerator, weights: Dictionary) -> Variant:
	return weights.keys()[rng.rand_weighted(PackedFloat32Array(weights.values()))]


## True when a car fits where it would stand.
static func has_room(world: WorldMap, car: Dictionary) -> bool:
	# Of cars too close together, the luckiest stays.
	if world.car_places_near(car.at, CAR_GAP).any(func(other: Dictionary) -> bool: return other.luck > car.luck):
		return false
	for corner: Vector2 in car.outline:
		# A bend can leave a corner off the road.
		if world.building_at(corner, WALL_GAP) >= 0 or not world.on_street(corner) or world.on_sidewalk(corner, 0.3):
			return false
	if world.on_sidewalk(car.at, 0.3):
		return false
	for chunk in WorldMap.chunks_in(car.bounds.grow(20.0)):
		for crossing: Dictionary in world.crossings_in(chunk):
			var across: Vector2 = crossing.along.orthogonal()
			var side: Vector2 = across * crossing.width / 2.0
			var depth: Vector2 = crossing.along * (StreetObjects.CROSSING_DEPTH / 2.0 + 0.6)
			var stripes := PackedVector2Array([crossing.at - side - depth, crossing.at + side - depth, crossing.at + side + depth, crossing.at - side + depth])
			if not Geometry2D.intersect_polygons(car.outline, stripes).is_empty():
				return false
	return true


# --- Building ---

static func add_solids(body: StaticBody3D, car: Dictionary, height := 0.0) -> void:
	StreetObjects.add_boxes(body, SOLIDS[car.kind], car.at, car.turn, height)


## All the cars given, as one mesh, with their paint in the vertex colors and the trunks
## to highlight marked as loot: see Containers.is_highlighted(). With the `ground` given,
## each stands on it and leans with the slope.
static func mesh_of(some: Array, ground: Terrain = null, searched := {}, run_seed := 0) -> ArrayMesh:
	if some.is_empty():
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var uv2s := PackedVector2Array()
	for car: Dictionary in some:
		var turn := Basis(Vector3.UP, car.turn)
		var height := 0.0
		if ground:
			height = ground.under(car.at)
			# One in a garage stands on its floor, which is level.
			if height == ground.at(car.at):
				turn = Basis(Quaternion(Vector3.UP, ground.normal_at(car.at))) * turn
		var highlighted := Containers.is_highlighted(Containers.key_of("trunk", car.at), searched, run_seed)
		for part: Array in [_part(car.kind), _part(car.kind + "Trunk")]:
			vertices.append_array(Transform3D(turn, Vector3(car.at.x, height, car.at.y)) * part[0])
			normals.append_array(Transform3D(turn, Vector3.ZERO) * part[1])
			uvs.append_array(part[2])
			var paint := PackedColorArray()
			paint.resize(part[0].size())
			paint.fill(car.color.srgb_to_linear())
			if part.size() > 3 and highlighted:
				for i in paint.size():
					paint[i].a = part[4][i]
				uv2s.append_array(part[3])
			colors.append_array(paint)
			uv2s.resize(vertices.size())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Reads the model file, unless that is done. Town.warm_up() does it before play starts.
static func load_parts() -> void:
	if _parts.is_empty():
		_parts = StreetObjects.read_parts("res://map/street/cars.glb")
		for kind: String in _parts:
			if kind.ends_with("Trunk"):
				_parts[kind].append_array(Loot.marks(_parts[kind]))


static func _part(kind: String) -> Array:
	load_parts()
	return _parts[kind]
