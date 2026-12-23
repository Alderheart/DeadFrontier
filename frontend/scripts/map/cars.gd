class_name Cars
extends RefCounted
## Broken-down cars, scattered over the streets. These are made up, not from the
## map data. Where they stand and what they look like is worked out from the
## numbers in the map tile itself, so a place has the same cars in every run and
## from whichever side the player comes.
##
## A car always lies wholly on its road, clear of crosswalks and walls. Trees,
## signs and sidewalks stand beside the road, so nothing has to make room for it.

## Mesh in models/cars.glb -> how common it is.
const KINDS := { "Sedan": 34, "Pickup": 26, "CrashedSedan": 22, "CrashedPickup": 18 }
## What people and bullets bump into, as [middle, half size, height] in the car's
## own space, seen from above: -Y is its front. The first is its footprint. Shots
## pass over a hood or a truck's bed, but not through the cabin.
const SOLIDS := {
	"Sedan": [[Vector2.ZERO, Vector2(1.2, 3.05), 1.1], [Vector2(0, 0.45), Vector2(1.0, 1.5), 1.75]],
	"Pickup": [[Vector2.ZERO, Vector2(1.3, 3.5), 1.35], [Vector2(0, -0.35), Vector2(1.1, 1.05), 2.2]],
	"CrashedSedan": [[Vector2(0, 0.1), Vector2(1.25, 2.95), 1.1], [Vector2(0, 0.45), Vector2(1.0, 1.5), 1.75]],
	"CrashedPickup": [[Vector2(0, 0.4), Vector2(1.35, 3.55), 1.35], [Vector2(0, -0.35), Vector2(1.1, 1.05), 2.2]],
}
## Paint -> how common it is, after what is really on the road: mostly white,
## black and greys, then blue and red. A little faded, as they have stood a while.
const PAINTS := {
	"d9d9d2": 24, "3a3d42": 20, "7d8286": 18, "a9aeb0": 14, # white, black, grey, silver
	"3f5f86": 7, "2f4260": 4, "9c3530": 6, "6e2a2c": 3, # blue, navy, red, maroon
	"46584a": 2, "a3957b": 2, "6b4f3c": 1, "b8783a": 1, # green, beige, brown, orange
}
## One place for a car every this many world units of road, and the chance that
## it has one. Service roads, such as those in car parks, get fewer.
const SPACING := 40.0
const CHANCE := 0.42
const SERVICE_CHANCE := 0.2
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

## Works out the cars of one tile, as { "kind", "at", "turn", "color", "outline",
## "bounds" }. `turn` is the car's rotation.y. The tile's crosswalks and
## buildings must have been added to the world already.
static func place(world: WorldMap, tile: VectorTile, at: Vector2i, budget: FrameBudget = null) -> Array[Dictionary]:
	var cars: Array[Dictionary] = []
	if not tile.layers.has("transportation"):
		return cars
	var layer: Dictionary = tile.layers.transportation
	var extent := float(layer.extent)
	# Tiles reach a little into their neighbours. Cars stay clear of the seam, so
	# that no two tiles put one in the same place.
	var inner := world.tile_rect_of(at).grow(-CAR_GAP / 2.0)
	var step := SPACING / (_unit_size(at) / extent)
	for feature: Dictionary in layer.features:
		var kind := str(feature.props.get("class", ""))
		if feature.shape != VectorTile.Shape.LINE or not WorldMap.ROAD_WIDTHS.has(kind) or WorldMap.FOOTPATHS.has(kind) \
				or str(feature.props.get("service", "")) == "driveway":
			continue
		var half: float = WorldMap.ROAD_WIDTHS[kind] * WorldMap.SCALE / 2.0
		var chance := SERVICE_CHANCE if kind == "service" else CHANCE
		for line: PackedVector2Array in feature.parts:
			# Measured in the tile's own units, which do not depend on where the run started.
			var walked := 0.0
			var next := step / 2.0
			for i in range(1, line.size()):
				var length := line[i - 1].distance_to(line[i])
				while next < walked + length:
					var spot := line[i - 1].lerp(line[i], (next - walked) / length)
					next += step
					var rng := RandomNumberGenerator.new()
					rng.seed = hash([at.x, at.y, roundi(spot.x), roundi(spot.y), "car"])
					if rng.randf() >= chance:
						continue
					var way := world._tile_point(at, line[i] / extent) - world._tile_point(at, line[i - 1] / extent)
					var car := _park(rng, world._tile_point(at, spot / extent), way.normalized(), half, int(feature.props.get("oneway", 0)))
					if inner.has_point(car.at) and _has_room(world, car, cars):
						cars.append(car)
				walked += length
			if budget:
				await budget.check()
	return cars


## The width of a tile in world units, from its own latitude.
static func _unit_size(at: Vector2i) -> float:
	var n := float(1 << WorldMap.ZOOM)
	return 360.0 / n * 111320.0 / cosh(PI * (1.0 - 2.0 * (at.y + 0.5) / n)) * WorldMap.SCALE


## Picks a car and how it came to a stop, on a road `half` wide to each side.
static func _park(rng: RandomNumberGenerator, on: Vector2, along: Vector2, half: float, oneway: int) -> Dictionary:
	var kind: String = _pick(rng, KINDS)
	var color := Color(str(_pick(rng, PAINTS)))
	var heading := along * (oneway if oneway != 0 else 1 if rng.randf() < 0.5 else -1)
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
	var car := { "kind": kind, "color": color, "turn": atan2(-turned.x, -turned.y) }
	# The footprint is not always centred on the car.
	car.at = on + Vector2(-heading.y, heading.x) * clampf(aside, -reach, reach) - (SOLIDS[kind][0][0] as Vector2).rotated(-car.turn)
	var outline := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		outline.append(car.at + (SOLIDS[kind][0][0] + size * corner).rotated(-car.turn))
	car.outline = outline
	car.bounds = WorldMap._bounds_of(outline)
	return car


static func _pick(rng: RandomNumberGenerator, weights: Dictionary) -> Variant:
	return weights.keys()[rng.rand_weighted(PackedFloat32Array(weights.values()))]


static func _has_room(world: WorldMap, car: Dictionary, cars: Array[Dictionary]) -> bool:
	for other in cars:
		if other.at.distance_to(car.at) < CAR_GAP:
			return false
	for corner: Vector2 in car.outline:
		# A bend can leave a corner off the road.
		if world.building_at(corner, WALL_GAP) >= 0 or not world.on_street(corner):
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

static func add_solids(body: StaticBody3D, car: Dictionary) -> void:
	StreetObjects.add_boxes(body, SOLIDS[car.kind], car.at, car.turn)


## All the cars given, as one mesh, with their paint in the vertex colors.
static func mesh_of(some: Array) -> ArrayMesh:
	if some.is_empty():
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	for car: Dictionary in some:
		var part := _part(car.kind)
		var turn := Basis(Vector3.UP, car.turn)
		vertices.append_array(Transform3D(turn, Vector3(car.at.x, 0, car.at.y)) * part[0])
		normals.append_array(Transform3D(turn, Vector3.ZERO) * part[1])
		uvs.append_array(part[2])
		var paint := PackedColorArray()
		paint.resize(part[0].size())
		paint.fill(car.color.srgb_to_linear())
		colors.append_array(paint)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _part(kind: String) -> Array:
	if _parts.is_empty():
		_parts = StreetObjects.read_parts("res://models/cars.glb")
	return _parts[kind]
