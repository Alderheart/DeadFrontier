class_name WallTrim
## What the outer walls and flat roofs of plainer buildings have: bands of stone round the
## windows, the big doors that trucks unload at, steel doors under a lamp, and air
## conditioners on the roof. BuildingDetails has them for single buildings, and Decorations
## gives them to others. They fit a wall of any length.
##
## The doors here are shut for good: only the doorways of WorldMap.walls_of() lead inside.

const FACE := MapChunk.WALL_THICKNESS / 2.0
const STONE := Color("cfcabd")
const DOOR := Color("bfb291")
const METAL := Color("9da2a3")
## Heights of the band over the windows of each floor, how far it stands out, and how wide
## the stone beside a window is. World units, like all here.
const BAND := Vector2(2.86, 3.2)
const BAND_OUT := 0.05
const BESIDE := 0.2
## How far the strip along a flat roof stands out, and how high it is.
const EDGE := Vector2(0.07, 0.34)
## Width and height of the two kinds of door, and what is left free beside them.
const LOADING := Vector2(4.2, 3.3)
const SERVICE := Vector2(1.25, 2.45)
const FRAME := 0.14
const PANELS := 5
## How far bollards stand from a loading door's sides and from the wall.
const BOLLARD := Vector2(0.45, 0.75)
## One air conditioner for this much roof, the most there are, and how far they stay from its edge.
const ROOF_PER_UNIT := 420.0
const MOST_UNITS := 5
const UNIT := Vector3(2.0, 1.25, 1.5)
const UNIT_MARGIN := 2.2


## The shut doors on a building's walls: { "at", "out", "half", "loading" }.
static func doors_of(world: WorldMap, id: int, look: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for field: String in ["loading_doors", "service_doors"]:
		for spot: Array in look.get(field, []):
			var on_wall := world.on_outline(id, world._lon_lat(spot))
			var loading := field == "loading_doors"
			found.append({ "at": on_wall.at, "out": on_wall.out, "loading": loading, "half": (LOADING.x if loading else SERVICE.x) / 2.0 + FRAME })
	return found


## The windows that such doors leave room for.
static func beside_doors(windows: Array, doors: Array[Dictionary]) -> Array:
	return windows.filter(func(window: Dictionary) -> bool:
		var middle: Vector2 = (window.a + window.b) / 2.0
		var half: float = window.a.distance_to(window.b) / 2.0
		return doors.all(func(door: Dictionary) -> bool:
			var away: Vector2 = middle - door.at
			return absf(away.dot(door.out)) > 0.3 or absf(away.cross(door.out)) > door.half + half + 0.1))


## Adds it all to the walls of a chunk, on a building with this `roof`.
static func draw(world: WorldMap, id: int, walls: MeshBuilder, roof: RoofMaker) -> void:
	var look := world.look_of(id)
	var trim: String = look.get("trim", "none")
	if trim == "edge":
		if not RoofMaker.is_pitched(world, id):
			_draw_edge(world, id, walls, roof)
	elif trim != "none":
		for level in mini(world.floors_seen(id), HouseRules.OWN_FLOORS):
			_draw_bands(world, id, level, walls, BuildingDetails.TRIMS[trim].color, look)
	for door in doors_of(world, id, look):
		var parts := PartMaker.new(walls, door.at, door.out, Vector2(0, id))
		if door.loading:
			_draw_loading_door(parts, roof.walls_top())
		else:
			_draw_service_door(parts)
	if look.get("roof_units", "none") != "none" and not RoofMaker.is_pitched(world, id):
		_draw_units(world, id, walls, roof)


## Metal along the top of the walls of a flat roof, over the cut ends of its boards.
static func _draw_edge(world: WorldMap, id: int, walls: MeshBuilder, roof: RoofMaker) -> void:
	for top: Dictionary in world.tops_of(id):
		var high := roof.walls_top(top.level)
		for wall in world.shell_on(id, top.level):
			var parts := PartMaker.new(walls, wall.a, WallFinishes.way_out(wall.a, wall.b, MapChunk.outline_on(world, id, top.level)), Vector2(top.level, id))
			parts.use(WallFinishes.Kind.STUCCO, BuildingDetails.TRIMS.edge.color)
			var to: float = (wall.b - wall.a).dot(parts.along)
			var past := (FACE + EDGE.x) * signf(to)
			parts.box(Vector2(-past, to + past), Vector2(FACE - 0.02, FACE + EDGE.x), Vector2(high - EDGE.y, high + 0.03))


## The bands of a floor past HouseRules.OWN_FLOORS once it is built.
static func draw_floor(world: WorldMap, id: int, level: int, walls: MeshBuilder) -> void:
	var look := world.look_of(id)
	var trim: String = look.get("trim", "none")
	if not trim in ["none", "edge"]:
		_draw_bands(world, id, level, walls, BuildingDetails.TRIMS[trim].color, look)


## The same while nobody is up there: only flat faces, with the windows' pictures over them.
static func draw_empty(world: WorldMap, id: int, level: int, walls: MeshBuilder) -> void:
	var trim: String = world.look_of(id).get("trim", "none")
	if trim in ["none", "edge"]:
		return
	var tag := Vector2(level + MapChunk.EMPTY, id)
	var base := level * HousePlan.FLOOR_HEIGHT
	for wall in world.shell_on(id, level):
		var out := WallFinishes.way_out(wall.a, wall.b, MapChunk.outline_on(world, id, level))
		if world.is_built_up(id, (wall.a + wall.b) / 2.0, out):
			continue
		var parts := PartMaker.new(walls, wall.a, out, tag)
		parts.use(WallFinishes.Kind.STUCCO, BuildingDetails.TRIMS[trim].color)
		var to: float = (wall.b - wall.a).dot(parts.along)
		var past := (FACE + BAND_OUT) * signf(to)
		_flat(parts, Vector2(-past, to + past), FACE + BAND_OUT, Vector2(base + BAND.x, base + BAND.y))
	for window: Dictionary in world.windows_on(id, level):
		var parts := PartMaker.new(walls, (window.a + window.b) / 2.0, window.out, tag)
		parts.use(WallFinishes.Kind.STUCCO, BuildingDetails.TRIMS[trim].color)
		var half: float = window.a.distance_to(window.b) / 2.0 + BESIDE
		_flat(parts, Vector2(-half, half), FACE + BAND_OUT - 0.01, Vector2(base + Windows.KINDS[window.kind].bottom - 0.18, base + BAND.x + 0.01))


static func _flat(parts: PartMaker, t: Vector2, s: float, height: Vector2) -> void:
	parts.face([parts.place(t.x, s, height.x), parts.place(t.y, s, height.x), parts.place(t.y, s, height.y), parts.place(t.x, s, height.y)], parts.place((t.x + t.y) / 2.0, s - 1.0, height.x))


static func _draw_bands(world: WorldMap, id: int, level: int, walls: MeshBuilder, color: Color, look: Dictionary) -> void:
	var base := level * HousePlan.FLOOR_HEIGHT
	var fronts := Frontage.fronts_of(world, id) if level == 0 and look.get("shopfront", "none") != "none" else ([] as Array[Dictionary])
	for wall in world.shell_on(id, level):
		var out := WallFinishes.way_out(wall.a, wall.b, MapChunk.outline_on(world, id, level))
		var middle: Vector2 = (wall.a + wall.b) / 2.0
		if world.is_built_up(id, middle, out) or fronts.any(func(front: Dictionary) -> bool: return Windows.is_in_line(front, wall)):
			continue
		var parts := PartMaker.new(walls, wall.a, out, Vector2(level, id))
		parts.use(WallFinishes.Kind.STUCCO, color)
		var to: float = (wall.b - wall.a).dot(parts.along)
		var past := (FACE + BAND_OUT) * signf(to)
		parts.box(Vector2(-past, to + past), Vector2(FACE - 0.02, FACE + BAND_OUT), Vector2(base + BAND.x, base + BAND.y))
	for window: Dictionary in world.windows_on(id, level):
		var kind: Dictionary = Windows.KINDS[window.kind]
		if window.look == "hole":
			continue
		var parts := PartMaker.new(walls, (window.a + window.b) / 2.0, window.out, Vector2(level, id))
		parts.use(WallFinishes.Kind.STUCCO, color)
		var half: float = window.a.distance_to(window.b) / 2.0
		if fronts.any(func(front: Dictionary) -> bool: return absf((parts.at - front.a).dot(front.out)) < 0.3 and front.out.dot(window.out) > 0.9):
			continue
		for side: float in [-1.0, 1.0]:
			parts.box(Vector2(half * side, (half + BESIDE) * side), Vector2(FACE - 0.02, FACE + BAND_OUT - 0.01), Vector2(base + kind.bottom - 0.18, base + BAND.x + 0.01))
		if kind.top < BAND.x:
			parts.box(Vector2(-half, half), Vector2(FACE - 0.02, FACE + BAND_OUT - 0.02), Vector2(base + kind.top, base + BAND.x + 0.01))
		parts.box(Vector2(-half - BESIDE, half + BESIDE), Vector2(FACE - 0.02, FACE + BAND_OUT - 0.015), Vector2(base + kind.bottom - 0.18, base + kind.bottom - 0.02))


## A door of steel panels that rolls up, in a frame, with black bumpers for trucks.
static func _draw_loading_door(parts: PartMaker, walls_top: float) -> void:
	var half := LOADING.x / 2.0
	parts.use(WallFinishes.Kind.STUCCO, METAL)
	for side: float in [-1.0, 1.0]:
		parts.box(Vector2(half * side, (half + FRAME) * side), Vector2(FACE - 0.02, FACE + 0.09), Vector2(-0.3, LOADING.y + FRAME))
	parts.box(Vector2(-half, half), Vector2(FACE - 0.02, FACE + 0.09), Vector2(LOADING.y, LOADING.y + FRAME))
	parts.use(WallFinishes.Kind.STUCCO, DOOR.darkened(0.35))
	parts.box(Vector2(-half, half), Vector2(FACE - 0.02, FACE + 0.02), Vector2(-0.3, LOADING.y))
	parts.use(WallFinishes.Kind.STUCCO, DOOR)
	var high := LOADING.y / PANELS
	for i in PANELS:
		parts.box(Vector2(-half + 0.01, half - 0.01), Vector2(FACE, FACE + 0.05), Vector2(i * high + (0.02 if i > 0 else -0.3), (i + 1) * high - 0.02))
	parts.use(WallFinishes.Kind.STUCCO, PartMaker.DARK)
	for i in 4:
		var at := (i - 1.5) * LOADING.x / 4.6
		parts.box(Vector2(at - 0.24, at + 0.24), Vector2(FACE, FACE + 0.06), Vector2(3.0 * high + 0.18, 4.0 * high - 0.18))
	for side: float in [-1.0, 1.0]:
		parts.box(Vector2(half + FRAME + 0.02, half + FRAME + 0.24) * side, Vector2(FACE - 0.02, FACE + 0.16), Vector2(0.35, 0.95))
	if walls_top > LOADING.y + 0.45:
		_draw_lamp(parts, minf(LOADING.y + 0.5, walls_top - 0.1))


static func _draw_service_door(parts: PartMaker) -> void:
	var half := SERVICE.x / 2.0
	parts.use(WallFinishes.Kind.STUCCO, METAL)
	for side: float in [-1.0, 1.0]:
		parts.box(Vector2(half * side, (half + FRAME * 0.7) * side), Vector2(FACE - 0.02, FACE + 0.07), Vector2(-0.3, SERVICE.y + FRAME * 0.7))
	parts.box(Vector2(-half, half), Vector2(FACE - 0.02, FACE + 0.07), Vector2(SERVICE.y, SERVICE.y + FRAME * 0.7))
	parts.use(WallFinishes.Kind.STUCCO, DOOR)
	parts.box(Vector2(-half, half), Vector2(FACE - 0.02, FACE + 0.04), Vector2(-0.3, SERVICE.y))
	parts.use(WallFinishes.Kind.STUCCO, PartMaker.DARK)
	parts.box(Vector2(0.12, 0.38), Vector2(FACE, FACE + 0.05), Vector2(1.45, 2.05))
	parts.box(Vector2(-half + 0.1, -half + 0.26), Vector2(FACE, FACE + 0.11), Vector2(1.08, 1.14))
	parts.box(Vector2(-half, half), Vector2(FACE, FACE + 0.05), Vector2(-0.3, 0.14))
	_draw_lamp(parts, SERVICE.y + 0.55)


## A lamp on the wall that shines down, seen from below.
static func _draw_lamp(parts: PartMaker, height: float) -> void:
	parts.use(WallFinishes.Kind.STUCCO, PartMaker.DARK)
	parts.box(Vector2(-0.17, 0.17), Vector2(FACE - 0.02, FACE + 0.24), Vector2(height - 0.1, height + 0.06))
	parts.use(WallFinishes.Kind.STUCCO, Color("e6d8a8"))
	parts.box(Vector2(-0.13, 0.13), Vector2(FACE, FACE + 0.2), Vector2(height - 0.15, height - 0.1))


## Where air conditioners stand on a roof, with `margin` round each. The building's place
## decides, so they are the same in every run.
static func units_on(outline: PackedVector2Array, place_seed: int) -> PackedVector2Array:
	var spots := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([place_seed, "roof units"])
	var box := WorldMap._bounds_of(outline)
	var wanted := clampi(roundi(WorldMap._area(outline) / ROOF_PER_UNIT), 1, MOST_UNITS)
	for i in wanted * 8:
		var spot := box.position + box.size * Vector2(rng.randf(), rng.randf())
		if spots.size() < wanted and Geometry2D.is_point_in_polygon(spot, outline) and WorldMap._distance_to_outline(spot, outline) > UNIT_MARGIN \
				and Array(spots).all(func(other: Vector2) -> bool: return other.distance_to(spot) > UNIT.x * 2.5):
			spots.append(spot)
	return spots


static func _draw_units(world: WorldMap, id: int, walls: MeshBuilder, roof: RoofMaker) -> void:
	var outline := world.buildings[id]
	# In line with the longest wall.
	var longest := Vector2.ZERO
	for i in outline.size():
		var way := outline[i] - outline[i - 1]
		if way.length() > longest.length():
			longest = way
	for top: Dictionary in world.tops_of(id):
		if not top.above.is_empty():
			continue
		var base := roof.walls_top(top.level)
		for spot in units_on(top.outline, world._place_seed(id)):
			var parts := PartMaker.new(walls, spot, longest.normalized().orthogonal(), Vector2(top.level + 1, id))
			parts.use(WallFinishes.Kind.STUCCO, METAL)
			parts.box(Vector2(-UNIT.x, UNIT.x) / 2.0, Vector2(-UNIT.z, UNIT.z) / 2.0, Vector2(base + 0.12, base + UNIT.y))
			parts.use(WallFinishes.Kind.STUCCO, PartMaker.DARK)
			parts.box(Vector2(-UNIT.x, UNIT.x) / 2.0 * 0.9, Vector2(-UNIT.z, UNIT.z) / 2.0 * 0.9, Vector2(base, base + 0.12))
			for side: float in [-1.0, 1.0]:
				for i in 4:
					parts.box(Vector2(-0.8, 0.8), Vector2(UNIT.z / 2.0, UNIT.z / 2.0 + 0.02) * side, Vector2(base + 0.35 + i * 0.2, base + 0.45 + i * 0.2))
			parts.ring(Vector2(0.4, 0.0), 8, Vector2(0.42, 0.42), Vector2(base + UNIT.y, base + UNIT.y + 0.12))
