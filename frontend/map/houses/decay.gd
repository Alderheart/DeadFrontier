class_name Decay
## What the years and the end of the world did to a building: how worn it is, and what is
## missing from it. It depends on the building's place and never on the run, so that it is
## the same for everyone. `wear` in BuildingDetails sets it for single buildings.
##
## The stains, cracks, peeling and missing bricks, boards and tiles are drawn by
## building_walls.gdshader and roof.gdshader, which read the wear from the alpha of the
## color. Holes through a wall are windows without glass (see Windows), so that bullets,
## sight, furniture and the game server treat them as such. Nobody climbs through.

## Each step of wear and how common it is.
const LEVELS := ["kept", "worn", "damaged", "ruined"]
const COMMON := [0.12, 0.45, 0.28, 0.15]
## How many of a building's windows are smashed, and how many boarded up, by wear.
const BROKEN := [0.03, 0.09, 0.24, 0.45]
const BOARDED := [0.02, 0.06, 0.13, 0.15]
## One hole for about this much floor in square world units, by wear, and the most on a
## floor. At 0 there are none.
const FLOOR_PER_HOLE := [0.0, 0.0, 420.0, 150.0]
const MOST_HOLES := 5
## Only this many floors have holes, from the ground up.
const FLOORS := HouseRules.OWN_FLOORS
const HOLES := ["hole", "hole_wide", "hole_high"]
## Wall kept around a hole: to a corner, and to a window, doorway or inner wall.
const CORNER_GAP := 0.6
const GAP := 0.4
const TRIES := 14
const FACE := MapChunk.WALL_THICKNESS / 2.0
const WOOD := Color("7d6a52")
const OLD_WOOD := Color("5f5344")
const LATH := 0.13


## 0 for a building that was looked after, up to 3 for a ruin.
static func wear_of(world: WorldMap, id: int) -> int:
	if world.fixed_plans.has(id):
		return 0
	var picked: String = world.shape_of(id).get("wear", "")
	if not picked.is_empty():
		return LEVELS.find(picked)
	var luck := posmod(hash([world._place_seed(id), "wear"]), 1000) / 1000.0
	for wear in COMMON.size():
		luck -= COMMON[wear]
		if luck < 0.0:
			return wear
	return 0


## A color with the wear in it that the shader of walls reads.
static func marked(color: Color, wear: int) -> Color:
	return Color(color, 1.0 - wear / 3.0)


## What WallFinishes.outside_of() gives, marked.
static func outside_of(world: WorldMap, id: int) -> Dictionary:
	var made := WallFinishes.outside_of(world, id)
	made.color = marked(made.color, wear_of(world, id))
	return made


## The holes in the outer walls of a floor that people can be on, clear of its `windows`.
static func holes_on(world: WorldMap, id: int, level: int, windows: Array, look: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var each: float = FLOOR_PER_HOLE[wear_of(world, id)]
	if each == 0.0 or level >= FLOORS:
		return found
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world._place_seed(id), "holes", level])
	var wanted := clampi(roundi(WorldMap._area(world.buildings[id]) / each + rng.randf_range(-0.5, 0.5)), 0, MOST_HOLES)
	var walls := world.shell_on(id, level)
	var inner := world.walls_on(id, level).filter(func(wall: Dictionary) -> bool: return not wall.has("miters"))
	var fronts := world.walls_of(id).filter(func(wall: Dictionary) -> bool: return wall.get("front", false)) if world.porch_of(id) or look.get("shopfront", "none") != "none" else []
	var taken := windows.duplicate()
	for attempt in wanted * TRIES if not walls.is_empty() else 0:
		# All drawn every time, so that one hole does not move the others.
		var wall: Dictionary = walls[rng.randi_range(0, walls.size() - 1)]
		var kind: String = HOLES[rng.randi_range(0, HOLES.size() - 1)]
		var along_by := rng.randf()
		if found.size() == wanted:
			break
		var a: Vector2 = wall.a
		var length := a.distance_to(wall.b)
		var half: float = Windows.KINDS[kind].width / 2.0
		var room := length - (half + CORNER_GAP) * 2.0
		if room < 0.0 or wall.has("garage") or fronts.any(func(front: Dictionary) -> bool: return Windows.is_in_line(front, wall)):
			continue
		var along: Vector2 = (wall.b - a) / length
		var middle := a + along * (half + CORNER_GAP + room * along_by)
		var out := WallFinishes.way_out(wall.a, wall.b, world.buildings[id] if level == 0 or not world.has_rooms_on(id, level) else world.plan_of(id).upper_outline)
		var hole := { "a": middle - along * half, "b": middle + along * half, "out": out, "kind": kind, "look": "hole", "open": true }
		if wall.has("door_at") and wall.door_at.distance_to(middle) < half + wall.get("door_width", WorldMap.DOOR_WIDTH) / 2.0 + GAP:
			continue
		if taken.any(func(window: Dictionary) -> bool:
				return ((window.a + window.b) / 2.0).distance_to(middle) < half + window.a.distance_to(window.b) / 2.0 + GAP):
			continue
		var ends: Vector2 = along * (half + GAP)
		if inner.any(func(other: Dictionary) -> bool: return _apart(middle - ends, middle + ends, other.a, other.b) < MapChunk.WALL_THICKNESS):
			continue
		if [-half, 0.0, half].any(func(t: float) -> bool: return world.is_built_up(id, middle + along * t, out)):
			continue
		found.append(hole)
		taken.append(hole)
	return found


static func _apart(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	var nearest := Geometry2D.get_closest_points_between_segments(a, b, c, d)
	return nearest[0].distance_to(nearest[1])


## Adds what shows in and under each hole to the walls of a chunk: the thickness of the
## wall, broken bricks or boards round the edge, and rubble at its foot.
static func draw(world: WorldMap, id: int, walls: MeshBuilder, outside: Dictionary) -> void:
	if FLOOR_PER_HOLE[wear_of(world, id)] == 0.0:
		return
	var masonry: bool = outside.kind in [WallFinishes.Kind.BRICK, WallFinishes.Kind.BLOCKS]
	var color := Color(outside.color, 1.0)
	for level in mini(world.floors_seen(id), FLOORS):
		if level > 0 and not world.has_rooms_on(id, level):
			continue
		for window: Dictionary in world.windows_on(id, level):
			if window.look != "hole":
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([world._place_seed(id), "rubble", level, window.kind])
			var parts := PartMaker.new(walls, window.a if (window.b - window.a).dot(Vector2(-window.out.y, window.out.x)) > 0.0 else window.b, window.out, Vector2(level, id))
			# Windows.shape_of() is measured from `a`, and the parts from whichever end is on
			# the left of someone looking out.
			var shape := Windows.shape_of(Windows.KINDS[window.kind])
			if parts.at != window.a:
				for i in shape.size():
					shape[i].x = Windows.KINDS[window.kind].width - shape[i].x
			var base: float = level * HousePlan.FLOOR_HEIGHT + Windows.KINDS[window.kind].bottom
			_line(parts, shape, base, WallFinishes.Kind.STUCCO, color.darkened(0.25) if masonry else WOOD)
			if masonry:
				_break_bricks(parts, shape, base, outside.kind, color, rng)
			else:
				_break_boards(parts, shape, base, outside.kind, color, rng)
			_drop_rubble(world, id, parts, Windows.KINDS[window.kind].width, level, masonry, outside.kind, color, rng)


## The inside of the hole, as deep as the wall.
static func _line(parts: PartMaker, shape: PackedVector2Array, base: float, kind: WallFinishes.Kind, color: Color) -> void:
	parts.use(kind, color)
	var middle := Vector2.ZERO
	for corner in shape:
		middle += corner / shape.size()
	for i in shape.size():
		var a := shape[i - 1]
		var b := shape[i]
		# Seen from the middle of the hole.
		var beyond := (a + b) - middle
		parts.face([parts.place(a.x, -FACE, base + a.y), parts.place(b.x, -FACE, base + b.y), parts.place(b.x, FACE, base + b.y), parts.place(a.x, FACE, base + a.y)] as Array[Vector3],
				parts.place(beyond.x, 0.0, base + beyond.y))


## Bricks that still hold on round the edge, each reaching into the hole by its own amount.
static func _break_bricks(parts: PartMaker, shape: PackedVector2Array, base: float, kind: WallFinishes.Kind, color: Color, rng: RandomNumberGenerator) -> void:
	var size := Vector2(0.46, 0.15) if kind == WallFinishes.Kind.BRICK else Vector2(0.6, 0.3)
	for i in shape.size():
		var a := shape[i - 1]
		var b := shape[i]
		for n in maxi(roundi(a.distance_to(b) / size.x), 1):
			var at := a.lerp(b, rng.randf())
			var high := snappedf(base + at.y, size.y)
			var half := size.x * rng.randf_range(0.3, 0.5)
			parts.use(WallFinishes.Kind.STUCCO, color.darkened(rng.randf_range(0.0, 0.3)))
			parts.box(Vector2(at.x - half, at.x + half), Vector2(-FACE + rng.randf_range(0.02, 0.08), FACE - rng.randf_range(0.01, 0.06)), Vector2(high - size.y * 0.45, high + size.y * 0.45))


## The studs inside a wall of wood, with laths across them, and splintered boards.
static func _break_boards(parts: PartMaker, shape: PackedVector2Array, base: float, kind: WallFinishes.Kind, color: Color, rng: RandomNumberGenerator) -> void:
	var box := WorldMap._bounds_of(shape)
	parts.use(WallFinishes.Kind.STUCCO, WOOD)
	for t in range(1, floori(box.size.x / 0.55) + 1):
		var x := t * box.size.x / (floori(box.size.x / 0.55) + 1.0) + rng.randf_range(-0.04, 0.04)
		var across := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([Vector2(x, -1.0), Vector2(x, box.size.y + 1.0)]), shape)
		if across.is_empty():
			continue
		var low := minf(across[0][0].y, across[-1][-1].y)
		var high := maxf(across[0][0].y, across[-1][-1].y)
		# One of them is snapped off.
		if t == 1 and rng.randf() < 0.6:
			high = lerpf(low, high, rng.randf_range(0.3, 0.7))
		parts.box(Vector2(x - 0.045, x + 0.045), Vector2(-0.07, 0.05), Vector2(base + low - 0.05, base + high + 0.05))
	var rows := floori(box.size.y / LATH)
	for row in rows:
		var y := (row + 0.5) * LATH
		var across := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([Vector2(-1.0, y), Vector2(box.size.x + 1.0, y)]), shape)
		if across.is_empty():
			continue
		var from := minf(across[0][0].x, across[-1][-1].x)
		var to := maxf(across[0][0].x, across[-1][-1].x)
		for side in 2:
			# Laths of the room's plaster behind the studs, and what is left of the boards in front.
			for front: bool in [false, true]:
				if rng.randf() < (0.35 if front else 0.45):
					continue
				var reach := (to - from) * rng.randf_range(0.04, 0.2 if front else 0.34)
				var ends := Vector2(from - 0.05, from + reach) if side == 0 else Vector2(to - reach, to + 0.05)
				if front:
					parts.use(WallFinishes.Kind.STUCCO, color.darkened(rng.randf_range(0.05, 0.3)) if kind == WallFinishes.Kind.SIDING else OLD_WOOD)
				else:
					parts.use(WallFinishes.Kind.STUCCO, OLD_WOOD.lightened(rng.randf_range(0.0, 0.2)))
				parts.box(ends, Vector2(0.075, FACE - 0.015) if front else Vector2(-FACE + 0.01, -0.09), Vector2(base + y - LATH * 0.38, base + y + LATH * 0.38))


## Pieces of the wall on the ground outside, and a few on the floor inside.
static func _drop_rubble(world: WorldMap, id: int, hole: PartMaker, wide: float, level: int, masonry: bool, kind: WallFinishes.Kind, color: Color, rng: RandomNumberGenerator) -> void:
	var floor_at := level * HousePlan.FLOOR_HEIGHT
	for n in 22:
		var inside := n < 6
		var t := wide * (0.5 + (rng.randf() + rng.randf() - 1.0) * 0.8)
		var s := FACE + 0.12 + rng.randf() * rng.randf() * (0.7 if inside else 1.5)
		var spot := hole.at + hole.along * t + hole.out * (-s if inside else s)
		var size := Vector3(rng.randf_range(0.1, 0.28), rng.randf_range(0.06, 0.17), rng.randf_range(0.08, 0.18))
		if not masonry:
			size = Vector3(rng.randf_range(0.25, 0.7), rng.randf_range(0.02, 0.05), rng.randf_range(0.05, 0.11))
		var turn := rng.randf_range(-PI, PI) if not masonry else rng.randf_range(-1.2, 1.2)
		var shade := rng.randf_range(0.0, 0.35)
		var bare := rng.randf() < 0.5
		if world.building_at(spot) != (id if inside else -1):
			continue
		var ground := floor_at if inside else world.ground.at(spot) - world.ground.floor_of(id)
		# Closer to the wall it lies on top of other pieces.
		if not inside and s < 0.45 and masonry:
			ground += rng.randf_range(0.0, 0.12)
		var piece := PartMaker.new(hole.builder, spot, Vector2.from_angle(turn + hole.out.angle()), Vector2(level if inside else 0, id))
		piece.use(WallFinishes.Kind.STUCCO, (color if masonry or not bare and kind == WallFinishes.Kind.SIDING else WOOD).darkened(shade))
		piece.box(Vector2(-size.x, size.x), Vector2(-size.z, size.z), Vector2(ground - 0.04, ground + size.y), rng.randf_range(-0.06, 0.08))
