class_name WallFinishes
extends RefCounted
## What the walls of each building are made of outside, and the paint inside. It depends
## on the kind of building and its place, never on the run. houses/walls.png holds the
## pictures (tools/make_textures.gd) and houses/building_walls.gdshader lays them.

## In the order of the pictures. PAINT is for the inside.
enum Kind { PAINT, SIDING, BRICK, STUCCO, BLOCKS }

## Kind of building (WorldMap.kind_of()) -> what it can be made of. More than once is
## more likely.
const OF := {
	"house": [Kind.SIDING, Kind.SIDING, Kind.SIDING, Kind.BRICK, Kind.BRICK, Kind.STUCCO],
	"flats": [Kind.BRICK, Kind.BRICK, Kind.BRICK, Kind.SIDING, Kind.STUCCO],
	"shop": [Kind.BRICK, Kind.BRICK, Kind.STUCCO, Kind.BLOCKS],
	"offices": [Kind.BRICK, Kind.BRICK, Kind.STUCCO],
	"school": [Kind.BRICK],
	"church": [Kind.BRICK, Kind.BRICK, Kind.SIDING],
	"depot": [Kind.BLOCKS, Kind.BLOCKS, Kind.BRICK],
	# Garages and sheds.
	"": [Kind.SIDING, Kind.SIDING, Kind.BRICK, Kind.BLOCKS],
}
## Floors of two buildings that differ by less than this are taken to be level.
const STEP := 0.02
const COLORS := {
	Kind.PAINT: [Color("c2b8a3"), Color("b9b5ab"), Color("a9b1a4"), Color("a7b0b6"), Color("c4b398"), Color("b8a9a0")],
	Kind.SIDING: [Color("d0cdc2"), Color("bfb294"), Color("93a2ab"), Color("94a08a"), Color("aaa59b"), Color("c4b27c"), Color("8a6f63")],
	Kind.BRICK: [Color("98563f"), Color("84493a"), Color("a56d4e"), Color("8f6a56")],
	Kind.STUCCO: [Color("c9bb9e"), Color("bdb3a3"), Color("c4a98a"), Color("aeb0ab")],
	Kind.BLOCKS: [Color("9b9a95"), Color("a8a294"), Color("8d9296")],
}


## The outside of a building: { "kind", "color" }. What was picked for it comes first,
## then what the map says it is made of.
static func outside_of(world: WorldMap, id: int) -> Dictionary:
	var place_seed := world._place_seed(id)
	var mapped: String = BuildingDetails.MATERIAL_OF_FACADE.get(world.facts_of(id).facade, "")
	var material: String = world.saved_details(id).get("material", mapped)
	var made := outside(world.kind_of(id), place_seed)
	if BuildingDetails.MATERIALS.has(material):
		var kind: Kind = BuildingDetails.MATERIALS[material].kind
		made = { "kind": kind, "color": _color(kind, place_seed) }
	var paint: String = world.saved_details(id).get("color", "")
	if BuildingDetails.PAINTS.has(paint):
		made.color = BuildingDetails.PAINTS[paint].color
	return made


static func outside(building: String, place_seed: int) -> Dictionary:
	var choices: Array = OF.get(building, OF.shop)
	var kind: Kind = choices[posmod(hash([place_seed, "walls"]), choices.size())]
	return { "kind": kind, "color": _color(kind, place_seed) }


static func paint_of(place_seed: int) -> Color:
	return _color(Kind.PAINT, place_seed)


static func _color(kind: Kind, place_seed: int) -> Color:
	return COLORS[kind][posmod(hash([place_seed, "wall color", kind]), COLORS[kind].size())]


## Gives the triangles added to `walls` since it had `from` corners their finish, where
## they face `out`. They belong to the outer wall from a to b on this floor, or to the
## roof if it is the floor above the last. Houses in a row share a wall, so the outside of
## one lies in the very same place as the inside of the next and the two would flicker.
## What a neighbour covers is therefore left out. With `flat_roof` the wall is the low one
## round a flat roof, which others of the same height cover too.
##
## On a hill the next house can stand lower, and then covers this wall only up to where
## its own ends: `partly` and `partly_below` hold those stretches, each with the height
## above this building's floor from which the wall is seen again.
static func finish(walls: MeshBuilder, from: int, world: WorldMap, id: int, level: int, a: Vector2, b: Vector2, out: Vector2, made: Dictionary, flat_roof := false) -> void:
	var partly: Array[Vector3] = []
	var partly_below: Array[Vector3] = []
	var covered := covered_by_neighbours(world, id, level, a, b, out, flat_roof, partly)
	# Walls start a little below the top of those they stand on, beside the rooms there.
	var below: Array[Vector2] = covered_by_neighbours(world, id, level - 1, a, b, out, false, partly_below) if level > 0 else covered
	if level == 0:
		partly_below = partly
	var joint := (level - 1) * HousePlan.FLOOR_HEIGHT + MapChunk.WALL_HEIGHT
	var high := world.wall_height(id) if id >= 0 else MapChunk.WALL_HEIGHT
	if level == 0 and high > MapChunk.WALL_HEIGHT:
		# Above the usual height, only what neighbours with a floor there or as high a room cover.
		below = covered
		partly_below = partly
		partly = []
		covered = covered_by_neighbours(world, id, 1, a, b, out, false, partly)
		joint = MapChunk.WALL_HEIGHT
	var facing := Vector3(out.x, 0.0, out.y)
	if covered.is_empty() and below.is_empty() and partly.is_empty() and partly_below.is_empty():
		for i in range(from, walls.vertices.size()):
			if walls.normals[i].dot(facing) > 0.5:
				walls.colors[i] = made.color
				walls.uv2s[i].y = made.kind
		return
	var added := walls.cut_from(from)
	var before := walls.color
	for i in range(0, added.vertices.size(), 3):
		var corners := added.vertices.slice(i, i + 3)
		var uv2 := added.uv2s[i]
		var pieces: Array[PackedVector3Array] = [corners]
		walls.color = added.colors[i]
		if added.normals[i].dot(facing) > 0.5:
			walls.color = made.color
			uv2.y = made.kind
			pieces = _uncovered(Geometry3D.clip_polygon(corners, Plane(Vector3.DOWN, -joint)), a, out, covered, partly)
			pieces.append_array(_uncovered(Geometry3D.clip_polygon(corners, Plane(Vector3.UP, joint)), a, out, below, partly_below))
		for piece in pieces:
			for j in range(2, piece.size()):
				walls.add_triangle(piece[0], piece[j - 1], piece[j], added.normals[i], added.uvs[i], uv2)
	walls.color = before


## What is left of a flat piece of a wall outside the stretches of `covered`, and in those
## of `partly` above the height that each is covered to.
static func _uncovered(corners: PackedVector3Array, a: Vector2, out: Vector2, covered: Array[Vector2], partly: Array[Vector3] = []) -> Array[PackedVector3Array]:
	var left: Array[PackedVector3Array] = []
	var along := Vector3(-out.y, 0.0, out.x)
	var start := along.dot(Vector3(a.x, 0.0, a.y))
	var hidden := covered
	if not partly.is_empty():
		hidden = covered.duplicate()
		for stretch in partly:
			hidden.append(Vector2(stretch.x, stretch.y))
			# What looks out over the lower house.
			var over := Geometry3D.clip_polygon(corners, Plane(Vector3.DOWN, -stretch.z))
			if over.size() > 2:
				over = Geometry3D.clip_polygon(over, Plane(along, start + stretch.y))
			if over.size() > 2:
				over = Geometry3D.clip_polygon(over, Plane(-along, -start - stretch.x))
			if over.size() > 2:
				left.append(over)
		hidden.sort()
	for gap in gaps_between(hidden):
		var piece := corners
		if piece.size() > 2:
			piece = Geometry3D.clip_polygon(piece, Plane(along, start + gap.y))
		if piece.size() > 2:
			piece = Geometry3D.clip_polygon(piece, Plane(-along, -start - gap.x))
		if piece.size() > 2:
			left.append(piece)
	return left


## What sorted stretches leave free, from far before the first to far past the last.
static func gaps_between(covered: Array[Vector2]) -> Array[Vector2]:
	var gaps: Array[Vector2] = []
	var from := -1.0e4
	for stretch in covered:
		if stretch.x > from:
			gaps.append(Vector2(from, stretch.x))
		from = maxf(from, stretch.y)
	gaps.append(Vector2(from, 1.0e4))
	return gaps


## The stretches of an outer wall's face that other buildings cover on this floor, sorted
## and measured from a. They grow to the left of someone looking in. At the front, each wall
## reaches half its thickness past the corner it shares, over the front of the next house.
##
## Where the world has hills, a neighbour's floor can be higher or lower than this
## building's. One that reaches only part of the way up this floor's wall is not in the
## answer: it is added to `partly`, if given, as a stretch and the height above this
## building's floor that it covers the wall to.
static func covered_by_neighbours(world: WorldMap, id: int, level: int, a: Vector2, b: Vector2, out: Vector2, flat_roof := false, partly: Variant = null) -> Array[Vector2]:
	const HALF := MapChunk.WALL_THICKNESS / 2.0
	var covered: Array[Vector2] = []
	var along := Vector2(-out.y, out.x)
	var length := (b - a).dot(along)
	var from := minf(0.0, length)
	var to := maxf(0.0, length)
	# Just outside the face, and past both ends just inside the middle of the wall.
	var lines := [[from - HALF, to + HALF, HALF + 0.01], [from - HALF * 3.0, from, -0.02], [to, to + HALF * 3.0, -0.02]]
	for other in world.buildings_near(Rect2(a, Vector2.ZERO).expand(b).grow(HALF * 4.0)):
		var floors := world.floors_seen(other)
		if world.wall_height(other) > MapChunk.WALL_HEIGHT and world.wall_height(id) > MapChunk.WALL_HEIGHT:
			floors += 1
		if other == id:
			continue
		# How much higher the neighbour stands than this building.
		var step := world.ground.floor_of(other) - world.ground.floor_of(id) if id >= 0 else 0.0
		var its_top := INF
		if absf(step) <= STEP:
			if floors < level or (floors == level and (not flat_roof or RoofMaker.is_pitched(world, other))):
				continue
		else:
			# On a hill floors do not line up, so it goes by where the neighbour's walls end
			# and where this floor's begin and end, all counted from this building's floor.
			var storeys := world.floors_seen(other)
			its_top = step + (storeys - 1) * HousePlan.FLOOR_HEIGHT + (world.wall_height(other) if storeys == 1 else MapChunk.WALL_HEIGHT)
			if not RoofMaker.is_pitched(world, other):
				# The low wall round its flat roof stands in the same place too.
				its_top += RoofMaker.PARAPET
			if level > 0 and its_top <= (level - 1) * HousePlan.FLOOR_HEIGHT + MapChunk.WALL_HEIGHT + STEP:
				continue
			if its_top >= level * HousePlan.FLOOR_HEIGHT + (world.wall_height(id) if level == 0 else MapChunk.WALL_HEIGHT) - STEP:
				its_top = INF
		for line: Array in lines:
			var ends := PackedVector2Array([a + along * line[0] + out * line[2], a + along * line[1] + out * line[2]])
			for part in Geometry2D.intersect_polyline_with_polygon(ends, world.buildings[other]):
				var one := (part[0] - a).dot(along)
				var two := (part[-1] - a).dot(along)
				if absf(two - one) <= 0.01:
					continue
				if its_top == INF:
					covered.append(Vector2(minf(one, two), maxf(one, two)))
				elif partly != null:
					partly.append(Vector3(minf(one, two), maxf(one, two), its_top))
	covered.sort()
	return covered


## The way out of a building through one of its outer walls.
static func way_out(a: Vector2, b: Vector2, outline: PackedVector2Array) -> Vector2:
	var out := (b - a).orthogonal().normalized()
	return -out if Geometry2D.is_point_in_polygon((a + b) / 2.0 + out * 0.05, outline) else out
