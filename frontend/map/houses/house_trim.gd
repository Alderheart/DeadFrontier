class_name HouseTrim
## What houses and blocks of flats have on the outside: a chimney, shutters, gutters with
## their downspouts, iron fire escapes, and air conditioners in some windows. BuildingDetails
## has them for single buildings, and Decorations gives them to others. The more worn a
## building is (see Decay), the more of them hangs loose or has fallen off.
##
## They are only drawn. All that reaches out from a wall is over people's heads or thin.

const FACE := MapChunk.WALL_THICKNESS / 2.0
## Half of a chimney's width and depth, and how far it goes up over the ridge.
const CHIMNEY := Vector2(0.55, 0.42)
const CHIMNEY_HIGH := 1.15
const COURSE := 0.15
## A shutter's width and thickness.
const SHUTTER := Vector2(0.36, 0.05)
## The windows that have them, and how many are gone or hang from one hinge, by wear.
const SHUTTERED := ["sash", "wide"]
const SHUTTERS_GONE := [0.0, 0.06, 0.2, 0.4]
const SHUTTERS_LOOSE := [0.0, 0.08, 0.2, 0.3]
## A gutter's size, how far under the top of the wall it is, and its pipe.
const GUTTER := Vector2(0.13, 0.13)
const GUTTER_UNDER := 0.32
const PIPE := 0.085
const GUTTER_LEAST := 1.6
const GUTTERS_GONE := [0.0, 0.0, 0.2, 0.45]
const GUTTERS_LOOSE := [0.0, 0.1, 0.3, 0.45]
## A landing of a fire escape: half its length, how far it reaches out, and its railing.
const LANDING := Vector2(1.75, 1.05)
const LANDING_RAIL := 1.0
## How high above the ground its last ladder ends, out of everyone's reach.
const LADDER_END := 2.5
const IRON := Color("2e2b2a")
const RUST := Color("5e3a27")
## What goes with single windows is only on this many floors, from the ground up.
const FLOORS := HouseRules.OWN_FLOORS
## Higher buildings have no fire escape, but stairs inside that are safe from fire.
const ESCAPE_FLOORS := 6
## How many windows have an air conditioner, and its size.
const UNITS := 0.16
const UNIT := Vector3(0.74, 0.46, 0.42)


## Adds it all to the walls of a chunk, on a building with this `roof`.
static func draw(world: WorldMap, id: int, walls: MeshBuilder, roof: RoofMaker) -> void:
	var look := world.look_of(id)
	var wear := Decay.wear_of(world, id)
	var pitched := RoofMaker.is_pitched(world, id)
	var chimney: String = look.get("chimney", "none")
	if chimney != "none" and pitched and not roof.blocks.is_empty():
		_draw_chimney(world, id, walls, roof, chimney, wear)
	var gutters: String = look.get("gutters", "none")
	if gutters != "none" and pitched:
		_draw_gutters(world, id, walls, roof, BuildingDetails.GUTTERS[gutters].color, wear)
	var shutters: String = look.get("shutters", "none")
	if shutters != "none":
		for level in mini(world.floors_seen(id), FLOORS):
			_draw_shutters(world, id, level, walls, BuildingDetails.SHUTTERS[shutters].color, wear)
	var escape := escape_of(world, id, look)
	if not escape.is_empty():
		_draw_escape(world, id, walls, escape, wear)
	if look.get("window_units", "none") != "none":
		for level in mini(world.floors_seen(id), FLOORS):
			_draw_units(world, id, level, walls)


static func _rng(world: WorldMap, id: int, what: String, level := 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world._place_seed(id), what, level])
	return rng


## Rows of masonry up through the ridge, with a cap and two clay pots. That of a ruin has
## lost its top.
static func _draw_chimney(world: WorldMap, id: int, walls: MeshBuilder, roof: RoofMaker, kind: String, wear: int) -> void:
	var rng := _rng(world, id, "chimney")
	var outline := world.buildings[id]
	var longest := 0
	for i in outline.size():
		if outline[i].distance_to(outline[i - 1]) > outline[longest].distance_to(outline[longest - 1]):
			longest = i
	var a := outline[longest - 1]
	var b := outline[longest]
	var stand := roof.ridge_near(a.lerp(b, [0.2, 0.32, 0.7, 0.8][rng.randi_range(0, 3)]), WallFinishes.way_out(a, b, outline), CHIMNEY.x + 0.5)
	var parts := PartMaker.new(walls, stand.at, WallFinishes.way_out(a, b, outline), Vector2(world.floors_seen(id), id))
	var color: Color = BuildingDetails.CHIMNEYS[kind].color
	var made := WallFinishes.Kind.BRICK if kind == "brick" else WallFinishes.Kind.BLOCKS
	parts.use(made, Decay.marked(color, mini(wear, 1)))
	var high: float = stand.height + CHIMNEY_HIGH
	if wear == 3:
		high = stand.height + rng.randf_range(0.2, 0.45)
	parts.box(Vector2(-CHIMNEY.x, CHIMNEY.x), Vector2(-CHIMNEY.y, CHIMNEY.y), Vector2(stand.height - stand.sink - 0.3, high))
	if wear == 3:
		# What still stands of the rows above it, lower from one side to the other.
		var steps := 4
		for i in steps:
			var t := Vector2(-CHIMNEY.x, -CHIMNEY.x + CHIMNEY.x * 2.0 * (steps - i - rng.randf_range(0.1, 0.8)) / steps)
			parts.box(t, Vector2(-CHIMNEY.y + 0.01 * i, CHIMNEY.y - 0.12 * i), Vector2(high + i * COURSE, high + (i + 1) * COURSE))
		return
	parts.box(Vector2(-CHIMNEY.x - 0.07, CHIMNEY.x + 0.07), Vector2(-CHIMNEY.y - 0.07, CHIMNEY.y + 0.07), Vector2(high - COURSE * 2.0, high - COURSE))
	parts.use(WallFinishes.Kind.STUCCO, RoofMaker.COPING)
	parts.box(Vector2(-CHIMNEY.x - 0.1, CHIMNEY.x + 0.1), Vector2(-CHIMNEY.y - 0.1, CHIMNEY.y + 0.1), Vector2(high, high + 0.1))
	parts.use(WallFinishes.Kind.STUCCO, Color("9a5a3f"))
	for side: float in [-1.0, 1.0]:
		if side < 0.0 or wear < 2:
			parts.ring(Vector2(CHIMNEY.x * 0.48 * side, 0.0), 6, Vector2(0.17, 0.14), Vector2(high + 0.1, high + 0.42))


## Along the top of the walls that a roof drains over, not under gables.
static func _draw_gutters(world: WorldMap, id: int, walls: MeshBuilder, roof: RoofMaker, color: Color, wear: int) -> void:
	var rng := _rng(world, id, "gutters")
	var top := world.floors_seen(id) - 1
	var high := roof.walls_top(top) - GUTTER_UNDER
	var outline := MapChunk.outline_on(world, id, top) if world.plan_of(id) else world.buildings[id]
	for wall in world.shell_on(id, top):
		var gone: bool = rng.randf() < GUTTERS_GONE[wear]
		var loose: bool = rng.randf() < GUTTERS_LOOSE[wear]
		var at_end := rng.randf() < 0.5
		var out := WallFinishes.way_out(wall.a, wall.b, outline)
		var middle: Vector2 = (wall.a + wall.b) / 2.0
		var length: float = wall.a.distance_to(wall.b)
		if length < GUTTER_LEAST or not roof.gable_over(middle, out).is_empty() or world.is_built_up(id, middle, out):
			continue
		var parts := PartMaker.new(walls, middle, out, Vector2(top + 1, id))
		parts.use(WallFinishes.Kind.STUCCO, color)
		var half := length / 2.0
		var s := Vector2(FACE - 0.01, FACE + GUTTER.x)
		if loose:
			# It broke in two, and one half came down at its end.
			parts.box(Vector2(-half, 0.1), s, Vector2(high, high + GUTTER.y))
			parts.box(Vector2(0.16, half - 0.1), s + Vector2(0.02, 0.02), Vector2(high, high + GUTTER.y), -minf(half * 0.3, 0.8))
		elif not gone:
			parts.box(Vector2(-half, half), s, Vector2(high, high + GUTTER.y))
		# The pipe goes down close to the corner, to the ground or to the roof of a wing.
		var t := (half - 0.17) * (1.0 if at_end and not loose else -1.0)
		var foot := parts.at + parts.along * t + out * 0.5
		if world.building_at(foot) >= 0 and world.building_at(foot) != id or gone and rng.randf() < 0.6:
			continue
		var end := top * HousePlan.FLOOR_HEIGHT if world.building_at(foot) == id else 0.25
		if wall.has("door_at") and wall.door_at.distance_to(parts.at + parts.along * t) < wall.get("door_width", WorldMap.DOOR_WIDTH) / 2.0 + PIPE:
			continue
		var bottom := end + (0.0 if wear < 2 else rng.randf_range(0.0, 1.4))
		var over := Vector2(FACE - 0.01, FACE + PIPE)
		parts.box(Vector2(t - PIPE / 2.0, t + PIPE / 2.0), over, Vector2(bottom, high + 0.01))
		if bottom == end and end < 1.0:
			parts.box(Vector2(t - PIPE / 2.0, t + PIPE / 2.0), Vector2(FACE, FACE + 0.34), Vector2(end - PIPE, end + 0.01))
		for i in 2:
			var strap := lerpf(bottom, high, 0.25 + i * 0.5)
			parts.box(Vector2(t - PIPE, t + PIPE), Vector2(FACE - 0.01, FACE + PIPE + 0.012), Vector2(strap, strap + 0.05))


## A pair beside each window that leaves room for them.
static func _draw_shutters(world: WorldMap, id: int, level: int, walls: MeshBuilder, color: Color, wear: int) -> void:
	var rng := _rng(world, id, "shutters", level)
	var windows := world.windows_on(id, level)
	var shell := world.shell_on(id, level)
	for window: Dictionary in windows:
		if not window.kind in SHUTTERED or window.look == "hole":
			continue
		var kind: Dictionary = Windows.KINDS[window.kind]
		var parts := PartMaker.new(walls, (window.a + window.b) / 2.0, window.out, Vector2(level, id))
		var half: float = window.a.distance_to(window.b) / 2.0
		var y := Vector2(kind.bottom, kind.top) + Vector2.ONE * level * HousePlan.FLOOR_HEIGHT
		for side: float in [-1.0, 1.0]:
			var luck := rng.randf()
			var lean := rng.randf_range(0.08, 0.3) * side
			var middle := side * (half + 0.05 + SHUTTER.x / 2.0)
			var spot := parts.at + parts.along * middle
			if luck < SHUTTERS_GONE[wear] or not _is_free(spot, SHUTTER.x / 2.0, window, windows, shell):
				continue
			_draw_shutter(parts, middle, y, color, lean if luck > 1.0 - SHUTTERS_LOOSE[wear] else 0.0)


## True when a stretch of wall has no other window, doorway or corner in it.
static func _is_free(spot: Vector2, half: float, own: Dictionary, windows: Array, shell: Array[Dictionary]) -> bool:
	for window: Dictionary in windows:
		if not is_same(window, own) and Geometry2D.get_closest_point_to_segment(spot, window.a, window.b).distance_to(spot) < half + 0.04:
			return false
	for wall in shell:
		if Geometry2D.get_closest_point_to_segment(spot, wall.a, wall.b).distance_to(spot) > 0.02:
			continue
		if wall.door and wall.door_at.distance_to(spot) < half + wall.get("door_width", WorldMap.DOOR_WIDTH) / 2.0 + 0.04:
			return false
		return minf(wall.a.distance_to(spot), wall.b.distance_to(spot)) > half
	return false


## A frame with slats in it. One that leans hangs from its upper hinge.
static func _draw_shutter(parts: PartMaker, middle: float, y: Vector2, color: Color, lean: float) -> void:
	var half := SHUTTER.x / 2.0
	var pivot := Vector2(middle - half * signf(middle), y.y)
	var board := func(from: Vector2, to: Vector2, thick: Vector2) -> void:
		var near: Array[Vector3] = []
		var far: Array[Vector3] = []
		for corner: Vector2 in [from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)]:
			var at := pivot + (corner - pivot).rotated(lean)
			near.append(parts.place(at.x, thick.x, at.y))
			far.append(parts.place(at.x, thick.y, at.y))
		var inside := parts.place(pivot.x + (middle - pivot.x), (thick.x + thick.y) / 2.0, (from.y + to.y) / 2.0)
		parts.face(far, inside)
		for i in 4:
			parts.face([near[i], near[(i + 1) % 4], far[(i + 1) % 4], far[i]] as Array[Vector3], inside)
	parts.use(WallFinishes.Kind.STUCCO, color)
	board.call(Vector2(middle - half, y.x), Vector2(middle + half, y.y), Vector2(FACE, FACE + SHUTTER.y))
	parts.use(WallFinishes.Kind.STUCCO, color.darkened(0.35))
	var rows := roundi((y.y - y.x - 0.2) / 0.2)
	for i in rows:
		var low := lerpf(y.x + 0.1, y.y - 0.1, float(i) / rows) + 0.03
		board.call(Vector2(middle - half + 0.06, low), Vector2(middle + half - 0.06, low + 0.1), Vector2(FACE, FACE + SHUTTER.y + 0.012))


## Where a building's fire escape is: { "at", "out", "floors" }, or nothing. It goes on the
## longest wall that is not in front and has room before it.
static func escape_of(world: WorldMap, id: int, look: Dictionary) -> Dictionary:
	if look.get("fire_escape", "none") == "none" or world.floors_seen(id) < 2 or world.floors_seen(id) > ESCAPE_FLOORS:
		return {}
	var outline := MapChunk.outline_on(world, id, 1) if world.plan_of(id) else world.buildings[id]
	var fronts := world.walls_of(id).filter(func(wall: Dictionary) -> bool: return wall.get("front", false))
	var best := {}
	var longest := LANDING.x * 2.0 + 0.8
	for wall in world.shell_on(id, 1):
		var length: float = wall.a.distance_to(wall.b)
		if length <= longest or fronts.any(func(front: Dictionary) -> bool: return Windows.is_in_line(front, wall)):
			continue
		var middle: Vector2 = (wall.a + wall.b) / 2.0
		var out := WallFinishes.way_out(wall.a, wall.b, outline)
		var along := out.orthogonal() * LANDING.x
		if [-1.0, 0.0, 1.0].any(func(t: float) -> bool: return world.is_built_up(id, middle + along * t, out) or world.building_at(middle + along * t + out * 0.6) >= 0):
			continue
		longest = length
		best = { "at": middle, "out": out, "floors": world.floors_seen(id) }
	return best


## Landings of grating outside each floor but the first, with steep stairs between them.
static func _draw_escape(world: WorldMap, id: int, walls: MeshBuilder, escape: Dictionary, wear: int) -> void:
	var rng := _rng(world, id, "fire escape")
	var half := LANDING.x
	var s := Vector2(FACE, FACE + LANDING.y)
	const BAR := 0.035
	for level in range(1, int(escape.floors)):
		var parts := PartMaker.new(walls, escape.at, escape.out, Vector2(level, id))
		var base := level * HousePlan.FLOOR_HEIGHT - 0.12
		var iron := IRON.lerp(RUST, clampf(rng.randf_range(0.0, 0.3) + wear * 0.2, 0.0, 1.0))
		parts.use(WallFinishes.Kind.STUCCO, iron)
		parts.box(Vector2(-half, half), Vector2(s.y - 0.05, s.y), Vector2(base - 0.1, base + 0.04))
		for side: float in [-1.0, 1.0]:
			parts.box(Vector2(half - 0.05, half) * side, s, Vector2(base - 0.1, base + 0.04))
		# Slats to look through, which leave a gap where the stairs from below come up.
		for i in 7:
			var at := lerpf(s.x + 0.06, s.y - 0.12, i / 6.0)
			var from := -half + (1.25 if i > 3 and level > 1 else 0.0)
			parts.box(Vector2(from, half), Vector2(at, at + 0.075), Vector2(base, base + 0.025))
		var high := base + LANDING_RAIL
		var bent := rng.randf_range(-0.35, -0.15) if wear == 3 and rng.randf() < 0.5 else 0.0
		for up: float in [0.5, 1.0]:
			parts.box(Vector2(-half, half), Vector2(s.y - BAR, s.y), Vector2(base + up * LANDING_RAIL - BAR, base + up * LANDING_RAIL), bent)
			for side: float in [-1.0, 1.0]:
				parts.box(Vector2(half - BAR, half) * side, s, Vector2(base + up * LANDING_RAIL - BAR, base + up * LANDING_RAIL))
		for i in 8:
			var t := lerpf(-half + BAR, half - BAR, i / 7.0)
			parts.box(Vector2(t - 0.012, t + 0.012), Vector2(s.y - 0.028, s.y - 0.006), Vector2(base, high + bent * i / 7.0))
		# Struts down to the wall.
		for side: float in [-1.0, 1.0]:
			var t := (half - 0.2) * side
			var inside := parts.place(t - 1.0, 0.0, 0.0)
			parts.face([parts.place(t, s.y - 0.05, base - 0.05), parts.place(t, s.y - 0.12, base - 0.05), parts.place(t, FACE, base - 0.95), parts.place(t, FACE, base - 0.85)] as Array[Vector3], inside)
		if level + 1 < int(escape.floors):
			_draw_flight(parts, Vector2(half - 0.35, -half + 0.25), s.y - 0.3, base + 0.04, base + HousePlan.FLOOR_HEIGHT)
		if level == 1:
			# The last part is a ladder, drawn up out of reach. In a ruin it has fallen off.
			if wear < 3:
				var t := half - 0.55
				for side: float in [-0.2, 0.2]:
					parts.box(Vector2(t + side - 0.02, t + side + 0.02), Vector2(s.y + 0.01, s.y + 0.05), Vector2(LADDER_END, high + 0.25))
				for i in 9:
					var rung := lerpf(LADDER_END + 0.1, high, i / 8.0)
					parts.box(Vector2(t - 0.2, t + 0.2), Vector2(s.y + 0.015, s.y + 0.04), Vector2(rung, rung + 0.03))


## Stairs along the wall from one landing up to the next, as two sides with treads.
static func _draw_flight(parts: PartMaker, t: Vector2, s: float, from: float, to: float) -> void:
	for side: float in [-0.24, 0.24]:
		var ends := Vector2(minf(t.x, t.y), maxf(t.x, t.y))
		var climbs := to - from
		if t.y < t.x:
			parts.box(ends, Vector2(s + side - 0.015, s + side + 0.015), Vector2(to - 0.08, to + 0.06), -climbs)
		else:
			parts.box(ends, Vector2(s + side - 0.015, s + side + 0.015), Vector2(from - 0.08, from + 0.06), climbs)
	for i in range(1, 13):
		var at := lerpf(t.x, t.y, i / 13.0)
		var high := lerpf(from, to, i / 13.0)
		parts.box(Vector2(at - 0.1, at + 0.1), Vector2(s - 0.23, s + 0.23), Vector2(high - 0.015, high + 0.015))


## Boxes that stand in the lower half of some windows and stick out of them.
static func _draw_units(world: WorldMap, id: int, level: int, walls: MeshBuilder) -> void:
	var rng := _rng(world, id, "window units", level)
	for window: Dictionary in world.windows_on(id, level):
		var luck := rng.randf()
		if luck > UNITS or not window.kind in ["sash", "small"] or window.look in ["boarded", "hole"]:
			continue
		var parts := PartMaker.new(walls, (window.a + window.b) / 2.0, window.out, Vector2(level, id))
		var base: float = level * HousePlan.FLOOR_HEIGHT + Windows.KINDS[window.kind].bottom + 0.01
		var s := Vector2(-FACE - 0.08, FACE + UNIT.z)
		parts.use(WallFinishes.Kind.STUCCO, Color("b9b6aa").darkened(rng.randf_range(0.0, 0.2)))
		parts.box(Vector2(-UNIT.x, UNIT.x) / 2.0, s, Vector2(base, base + UNIT.y))
		parts.use(WallFinishes.Kind.STUCCO, PartMaker.DARK)
		for i in 5:
			var high := base + 0.07 + i * 0.075
			parts.box(Vector2(-0.3, 0.3), Vector2(s.y, s.y + 0.012), Vector2(high, high + 0.035))
			parts.box(Vector2(-0.3, 0.16), Vector2(s.x - 0.012, s.x), Vector2(high, high + 0.035))
		# Boards fill the window beside it.
		var half: float = window.a.distance_to(window.b) / 2.0
		parts.use(WallFinishes.Kind.STUCCO, Color("a8a598"))
		for side: float in [-1.0, 1.0]:
			parts.box(Vector2(UNIT.x / 2.0, half - 0.05) * side, Vector2(-0.02, 0.02), Vector2(base, base + UNIT.y))
