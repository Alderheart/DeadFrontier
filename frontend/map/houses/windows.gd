class_name Windows
## Where a house's windows go, and how any building's are drawn. They depend only on
## the building and its place, never on the run. Those that are open are holes in the
## wall with glass in them: nobody gets through, but bullets and sight do.
##
## A window is { "a", "b": its two ends on the middle line of an outer wall, "kind":
## one of KINDS, "out": the way out of the building, "look": one of LOOKS, "open" }. A HousePlan that lists its own
## in `windows`, without "out", keeps those; houses get theirs from ROOMS. Read them all with
## WorldMap.windows_on().

## How wide a window is, and how far above the floor it starts and ends. World
## units. "row" is where it is in windows.png, in pixels from the top.
const KINDS := {
	"sash": { "width": 1.6, "bottom": 0.95, "top": 2.7, "row": 0 },
	"wide": { "width": 3.0, "bottom": 0.95, "top": 2.7, "row": 56 },
	"small": { "width": 1.0, "bottom": 1.5, "top": 2.6, "row": 112 },
	# Its sides go straight up to "spring", and from there lean in to a point.
	"pointed": { "width": 1.5, "bottom": 0.85, "top": 3.1, "spring": 2.15, "row": 148 },
	# For rooms with a high ceiling.
	"tall": { "width": 1.5, "bottom": 1.2, "top": 5.4, "spring": 4.45, "row": 220 },
	# Half a circle on top, more or less.
	"arched": { "width": 1.5, "bottom": 0.9, "top": 3.0, "spring": 2.35, "round": true, "row": 356 },
	# Shop windows (see Frontage).
	"display": { "width": 2.8, "bottom": 0.55, "top": 2.8, "row": 424 },
	"display_narrow": { "width": 1.4, "bottom": 0.55, "top": 2.8, "row": 497 },
	# For rooms with a high ceiling, as in an old bank.
	"arched_tall": { "width": 2.0, "bottom": 1.0, "top": 5.0, "spring": 4.0, "round": true, "row": 570 },
	# Holes that something broke in the wall (see Decay). "ragged" goes round one from where
	# it meets the bottom of its box, by way of the right side, the top and the left side. It
	# meets each of them at the corners numbered in "meets".
	"hole": { "width": 1.4, "bottom": 0.75, "top": 2.05, "meets": [0, 3, 6, 9], "ragged": [Vector2(0.6, 0.0), Vector2(0.95, 0.12), Vector2(1.12, 0.3), Vector2(1.4, 0.55),
			Vector2(1.22, 0.85), Vector2(1.02, 1.08), Vector2(0.72, 1.3), Vector2(0.45, 1.14), Vector2(0.24, 1.0), Vector2(0.0, 0.7), Vector2(0.14, 0.4), Vector2(0.3, 0.2)] },
	"hole_wide": { "width": 2.2, "bottom": 0.5, "top": 2.45, "meets": [0, 4, 7, 10], "ragged": [Vector2(0.85, 0.0), Vector2(1.3, 0.1), Vector2(1.62, 0.3), Vector2(1.95, 0.42), Vector2(2.2, 0.9),
			Vector2(1.95, 1.35), Vector2(1.6, 1.62), Vector2(1.25, 1.95), Vector2(0.75, 1.72), Vector2(0.36, 1.5), Vector2(0.0, 1.05), Vector2(0.22, 0.62), Vector2(0.42, 0.25)] },
	"hole_high": { "width": 1.3, "bottom": 1.25, "top": 2.95, "meets": [0, 3, 6, 8], "ragged": [Vector2(0.7, 0.0), Vector2(0.98, 0.28), Vector2(1.1, 0.6), Vector2(1.3, 1.0),
			Vector2(1.08, 1.3), Vector2(0.85, 1.45), Vector2(0.5, 1.7), Vector2(0.2, 1.4), Vector2(0.0, 0.95), Vector2(0.2, 0.6), Vector2(0.38, 0.25)] },
}
## The windows each kind of room gets in each stretch of its outer wall: their
## kind, one for about how much wall, and the most. Rooms not named get none.
const ROOMS := {
	"living": ["wide", 5.6, 2], "family": ["wide", 5.6, 2], "sunroom": ["wide", 3.6, 5],
	"dining": ["sash", 3.4, 2], "kitchen": ["sash", 4.2, 2], "office": ["sash", 3.8, 2],
	"main_bedroom": ["sash", 3.6, 2], "bedroom": ["sash", 3.8, 2],
	"bath": ["small", 9.0, 1], "ensuite": ["small", 9.0, 1], "half_bath": ["small", 9.0, 1], "laundry": ["small", 9.0, 1],
	"hall": ["sash", 9.0, 1], "foyer": ["sash", 9.0, 1], "stairs": ["small", 9.0, 1],
}
## For the few houses that are one open space inside.
const NO_ROOMS := ["sash", 4.0, 4]
## For other buildings whose windows were picked. They are all alike whatever the room, as
## on real shops and offices, and a hall can be as long as the street.
const PICKED := ["sash", 4.0, 40]
## For buildings with stained glass, in every room.
const STAINED := ["pointed", 3.8, 8]
const ARCHED := ["arched", 3.4, 40]
const OFFICE := ["display_narrow", 3.2, 40]
## For the wall of a shop front, as close together as they go.
const DISPLAY_GAP := 0.3
## The straight pieces a round top is made of. An even number, so one corner is on top.
const ROUND_SIDES := 6
## Wall kept free at a corner, beside a doorway, and beside an inner wall.
const CORNER_GAP := 0.35
const ROOM_GAP := 0.25
## An upstairs window this close to being right above one below moves there.
const LINE_UP := 0.9
const STEP := 0.2

## The columns of windows.png. The first three are what a house has; the others are what
## happened to it since, and Decay says how often. A hole has the look "hole" and no picture.
const LOOKS := ["plain", "curtains", "blinds", "broken", "boarded"]
## Pixels to a world unit, and the width of a column.
const PIXELS := 32.0
const COLUMN := 96
const PICTURE_SIZE := Vector2(480, 700)
## How far the frame and the sill stand out from the wall, and how wide the frame is.
const FRAME_OUT := 0.06
const FRAME_WIDTH := 0.125
## The same for a window that is only a picture (see draw_flat()).
const FLAT_OUT := 0.12
const PANE_OUT := 0.04
const SILL_OUT := 0.17
const SILL_HEIGHT := 0.1
const SILL_PAST := 0.08
## The vertex color that tells windows.gdshader to leave out the glass.
const SEEN_THROUGH := Color.BLACK
## The same for stained glass, which daylight shines through.
const LIT_THROUGH := Color(0.0, 1.0, 0.0)


## The windows of one floor of a house, along `walls`, its outer walls there.
## `below` holds those of the ground floor, to line up with. `look` is what the building has
## of BuildingDetails (see WorldMap.look_of()).
static func place(world: WorldMap, id: int, level: int, walls: Array[Dictionary], below: Array, look := {}) -> Array[Dictionary]:
	var style: String = look.get("windows", "")
	var shopfront: bool = level == 0 and look.get("shopfront", "none") != "none"
	var only_front: bool = look.get("window_sides", "all") == "front"
	var plan := world.plan_of(id) if level == 0 or world.has_rooms_on(id, level) else null
	var found: Array[Dictionary] = []
	# A floor above a wing is smaller than the building, and looks out over it.
	var outline := MapChunk.outline_on(world, id, level)
	# Each part of each room, with a box around it to look there first.
	var parts := []
	for room: Dictionary in plan.on_floor(level).rooms if plan else []:
		for part: PackedVector2Array in room.parts:
			parts.append([WorldMap._bounds_of(part), part, room.type])
	var fronts := world.walls_of(id).filter(func(wall: Dictionary) -> bool: return wall.get("front", false)) if style == "front" or shopfront or only_front else []
	for wall in walls:
		var a: Vector2 = wall.a
		var length := a.distance_to(wall.b)
		if length < KINDS.small.width + CORNER_GAP * 2.0:
			continue
		var along: Vector2 = (wall.b - a) / length
		var out := along.orthogonal()
		if Geometry2D.is_point_in_polygon((a + wall.b) / 2.0 + out * 0.05, outline):
			out = -out
		# Also above the front door, where walls do not know that they are in front.
		var is_front := fronts.any(func(front: Dictionary) -> bool: return is_in_line(front, wall))
		if shopfront and is_front:
			for stretch: Dictionary in _stretches(parts, wall, length, along, out):
				found.append_array(_display(world, id, a, along, out, stretch))
			continue
		if style in ["", "none"] and not world.is_house(id) or only_front and not is_front:
			continue
		var stained := style == "stained" or style == "front" and is_front
		for stretch: Dictionary in _stretches(parts, wall, length, along, out):
			var rule: Array = STAINED if stained else ARCHED if style == "arched" else OFFICE if style == "office" else PICKED if not style.is_empty() and not world.is_house(id) else NO_ROOMS if plan == null else ROOMS.get(stretch.type, [])
			# Where no room is known, an inner wall may end.
			if rule.is_empty() or plan and stretch.type.is_empty():
				continue
			var kind: String = rule[0]
			if kind == "pointed" and wall.has("top") and world.is_main_room(id, stretch.type):
				kind = "tall"
			elif kind == "arched" and wall.has("top") and world.is_main_room(id, stretch.type):
				kind = "arched_tall"
			var room: float = stretch.to - stretch.from
			if kind == "wide" and room < KINDS.wide.width:
				kind = "sash"
			if kind != "small" and room < KINDS[kind].width:
				kind = "small"
			var width: float = KINDS[kind].width
			if room < width:
				continue
			var count := clampi(roundi(room / rule[1]), 1, mini(rule[2], floori(room / (width + ROOM_GAP * 2.0)) + 1))
			if stained and wall.get("front", false):
				count = 1 # one on each side of the front door
			if count * (width + ROOM_GAP) > room + ROOM_GAP:
				count -= 1
			var free_from: float = stretch.from
			for i in count:
				var at: float = stretch.from + room * (i + 0.5) / count
				var latest: float = stretch.to - (count - 1 - i) * (width + ROOM_GAP) - width / 2.0
				at = clampf(_lined_up(a + along * at, along, below, at), free_from + width / 2.0, latest)
				free_from = at + width / 2.0 + ROOM_GAP
				var middle := a + along * at
				# Houses that share a wall have none in it.
				if world.is_built_up(id, middle, out):
					continue
				found.append({ "a": middle - along * width / 2.0, "b": middle + along * width / 2.0, "out": out, "kind": kind })
	return found


## True when a wall is on one line with another, such as that of the front door.
static func is_in_line(front: Dictionary, wall: Dictionary) -> bool:
	var way: Vector2 = front.a.direction_to(front.b)
	return absf(way.cross(wall.a.direction_to(wall.b))) < 0.05 and absf(way.cross((wall.a + wall.b) / 2.0 - front.a)) < 0.3


## Shop windows side by side in the middle of a stretch.
static func _display(world: WorldMap, id: int, a: Vector2, along: Vector2, out: Vector2, stretch: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var room: float = stretch.to - stretch.from
	var kind := "display" if room >= KINDS.display.width else "display_narrow"
	var width: float = KINDS[kind].width
	var count := floori((room + DISPLAY_GAP) / (width + DISPLAY_GAP))
	for i in count:
		var middle: Vector2 = a + along * ((stretch.from + stretch.to) / 2.0 + (i - (count - 1) / 2.0) * (width + DISPLAY_GAP))
		if not world.is_built_up(id, middle, out):
			found.append({ "a": middle - along * width / 2.0, "b": middle + along * width / 2.0, "out": out, "kind": kind })
	return found


## The windows a HousePlan lists itself, each with its way out of the building.
static func facing_out(windows: Array, outline: PackedVector2Array) -> Array:
	return windows.map(func(window: Dictionary) -> Dictionary:
		var out: Vector2 = (window.b - window.a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((window.a + window.b) / 2.0 + out * 0.05, outline):
			out = -out
		return window.merged({ "out": out }))


## The stretches of a wall that belong to one room each and are clear of corners
## and doorways, as { "type", "from", "to" }, measured from the wall's start.
static func _stretches(parts: Array, wall: Dictionary, length: float, along: Vector2, out: Vector2) -> Array[Dictionary]:
	var stretches: Array[Dictionary] = []
	var last := []
	var steps := maxi(ceili(length / STEP), 1)
	for i in steps:
		var from := length * i / steps
		var to := length * (i + 1) / steps
		var spot: Vector2 = wall.a + along * (from + to) / 2.0 - out * 0.4
		# Mostly the same one as a step before.
		var here := last
		if last.is_empty() or not last[0].has_point(spot) or not Geometry2D.is_point_in_polygon(spot, last[1]):
			here = []
			for part: Array in parts:
				if part[0].has_point(spot) and Geometry2D.is_point_in_polygon(spot, part[1]):
					here = part
					break
		# Two empty ones are not the same array, but still the same stretch of no room.
		if stretches.is_empty() or not (is_same(here, last) or here.is_empty() and last.is_empty()):
			stretches.append({ "type": here[2] if not here.is_empty() else "", "from": from + ROOM_GAP, "to": to - ROOM_GAP })
			last = here
		else:
			stretches[-1].to = to - ROOM_GAP
	stretches[0].from = CORNER_GAP
	stretches[-1].to = length - CORNER_GAP
	if not wall.door:
		return stretches
	var door: float = (wall.door_at - wall.a).dot(along)
	var half: float = wall.get("door_width", WorldMap.DOOR_WIDTH) / 2.0 + CORNER_GAP
	var clear: Array[Dictionary] = []
	for stretch in stretches:
		if stretch.from < door + half and stretch.to > door - half:
			clear.append({ "type": stretch.type, "from": stretch.from, "to": door - half })
			clear.append({ "type": stretch.type, "from": door + half, "to": stretch.to })
		else:
			clear.append(stretch)
	return clear


## `at`, or where along the wall it is right above a window below that is close by.
static func _lined_up(middle: Vector2, along: Vector2, below: Array, at: float) -> float:
	var best := LINE_UP
	var move := 0.0
	for window: Dictionary in below:
		var off: Vector2 = (window.a + window.b) / 2.0 - middle
		if absf(off.dot(along.orthogonal())) < 0.1 and absf(off.dot(along)) < best:
			best = absf(off.dot(along))
			move = off.dot(along)
	return at + move


## The windows without an inner wall right along them. There is one where a room's side
## strays from the outline of the house, and it would fill the hole.
static func uncovered(windows: Array, walls: Array) -> Array:
	var inner := walls.filter(func(wall: Dictionary) -> bool: return not wall.has("miters"))
	return windows.filter(func(window: Dictionary) -> bool:
		var middle: Vector2 = (window.a + window.b) / 2.0
		return not inner.any(func(wall: Dictionary) -> bool:
			return Geometry2D.get_closest_point_to_segment(middle, wall.a, wall.b).distance_to(middle) < MapChunk.WALL_THICKNESS + 0.05))


## Gives each window of a floor its look, and says which are holes in the wall. Behind
## boards the wall stays whole, and so it does on floors without `rooms` to look into.
static func dress(windows: Array, level: int, seed_value: int, rooms: bool, wear := 1) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "windows"])
	# One household, so mostly one taste.
	var usual := rng.randi_range(0, 2)
	rng.seed = hash([seed_value, "windows", level])
	return windows.map(func(window: Dictionary) -> Dictionary:
		var luck := rng.randf()
		var other := rng.randi_range(0, 2)
		var look := 4 if luck < Decay.BOARDED[wear] else 3 if luck < Decay.BOARDED[wear] + Decay.BROKEN[wear] else usual if luck < 0.75 else other
		return window.merged({ "look": LOOKS[look], "open": rooms and LOOKS[look] != "boarded" }, true))


## True when sight does not pass its glass: nobody sees through blinds or stained glass.
static func is_opaque(kind: String, look: String) -> bool:
	return look == "blinds" or kind == "pointed" and look in ["plain", "curtains"]


## The corners of a kind of window, along its bottom and back over its top, from its lower
## left. With `inset`, those of what is left inside a frame that wide.
static func shape_of(kind: Dictionary, inset := 0.0) -> PackedVector2Array:
	var wide: float = kind.width
	var high: float = kind.top - kind.bottom
	var shape := PackedVector2Array([Vector2.ZERO, Vector2(wide, 0), Vector2(wide, high), Vector2(0, high)])
	if kind.has("spring"):
		var spring: float = kind.spring - kind.bottom
		var knee := lerpf(spring, high, 0.62)
		shape = PackedVector2Array([Vector2.ZERO, Vector2(wide, 0), Vector2(wide, spring), Vector2(wide * 0.8, knee), Vector2(wide / 2.0, high), Vector2(wide * 0.2, knee), Vector2(0, spring)])
		if kind.get("round", false):
			shape = PackedVector2Array([Vector2.ZERO, Vector2(wide, 0)])
			for i in ROUND_SIDES + 1:
				var way := Vector2.from_angle(PI * i / ROUND_SIDES)
				shape.append(Vector2(wide / 2.0 * (1.0 + way.x), spring + (high - spring) * way.y))
	if kind.has("ragged"):
		shape = PackedVector2Array(kind.ragged)
	if inset == 0.0:
		return shape
	var inner := PackedVector2Array()
	for i in shape.size():
		var before := (shape[i] - shape[i - 1]).normalized()
		var after := (shape[(i + 1) % shape.size()] - shape[i]).normalized()
		# Where the two sides beside this corner meet once both are moved in.
		var left := Vector2(-before.y, before.x)
		inner.append(Geometry2D.line_intersects_line(shape[i] + left * inset, before, shape[i] + Vector2(-after.y, after.x) * inset, after))
	return inner


## The triangles of wall that a pointed or round window leaves of the top of its hole, and a
## ragged one of all its corners, each as three
## spots measured from the hole's start and the window's bottom.
static func _corner_pieces(hole: Dictionary) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = []
	var shape := shape_of(KINDS[hole.kind])
	if KINDS[hole.kind].has("ragged"):
		var size := Vector2(KINDS[hole.kind].width, KINDS[hole.kind].top - KINDS[hole.kind].bottom)
		var corners := [Vector2(size.x, 0.0), size, Vector2(0.0, size.y), Vector2.ZERO]
		var meets: Array = KINDS[hole.kind].meets
		for n in 4:
			for i: int in range(meets[n], meets[n + 1] if n < 3 else shape.size()):
				pieces.append(PackedVector2Array([corners[n], shape[i], shape[(i + 1) % shape.size()]]))
		return pieces
	if not KINDS[hole.kind].has("spring"):
		return pieces
	@warning_ignore("integer_division")
	var top := (shape.size() + 1) / 2 # the corner in the middle
	for side: Array in [[Vector2(shape[1].x, shape[top].y), 2], [Vector2(0.0, shape[top].y), top]]:
		for i: int in range(side[1], side[1] + top - 2):
			pieces.append(PackedVector2Array([side[0], shape[i], shape[i + 1]]))
	return pieces


static func fill_corners(walls: MeshBuilder, hole: Dictionary, tag: Vector2) -> void:
	var along: Vector2 = hole.a.direction_to(hole.b)
	for piece in _corner_pieces(hole):
		for side: float in [1.0, -1.0]:
			var out := along.orthogonal() * side
			var corners := []
			for corner in piece:
				var at: Vector2 = hole.a + along * corner.x + out * MapChunk.WALL_THICKNESS / 2.0
				corners.append(Vector3(at.x, hole.bottom + corner.y, at.y))
			var normal := Vector3(out.x, 0, out.y)
			if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) > 0.0:
				corners.reverse()
			walls.add_triangle(corners[0], corners[1], corners[2], normal, tag, Vector2.ZERO)


## The same as what stops bullets.
static func corners_of(hole: Dictionary) -> Array[ConvexPolygonShape3D]:
	var shapes: Array[ConvexPolygonShape3D] = []
	var along: Vector2 = hole.a.direction_to(hole.b)
	for piece in _corner_pieces(hole):
		var points := PackedVector3Array()
		for corner in piece:
			for side: float in [1.0, -1.0]:
				var at: Vector2 = hole.a + along * corner.x + along.orthogonal() * MapChunk.WALL_THICKNESS / 2.0 * side
				points.append(Vector3(at.x, hole.bottom + corner.y, at.y))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		shapes.append(shape)
	return shapes


## The holes in a piece of a wall on one floor, from its start to its end, as { "a", "b",
## "bottom", "top", "kind", "opaque" }.
static func holes_in(windows: Array, start: Vector2, end: Vector2, level: int) -> Array:
	var along := start.direction_to(end)
	var length := start.distance_to(end)
	var holes := []
	for window: Dictionary in windows:
		var from: float = (window.a - start).dot(along)
		var to: float = (window.b - start).dot(along)
		if not window.open or absf((window.a - start).cross(along)) > 0.02 or absf((window.b - start).cross(along)) > 0.02 \
				or minf(from, to) < 0.0 or maxf(from, to) > length:
			continue
		var kind: Dictionary = KINDS[window.kind]
		var floor_at := level * HousePlan.FLOOR_HEIGHT
		holes.append({ "a": start + along * minf(from, to), "b": start + along * maxf(from, to), "from": minf(from, to),
				"bottom": floor_at + kind.bottom, "top": floor_at + kind.top, "kind": window.kind, "opaque": is_opaque(window.kind, window.look) })
	holes.sort_custom(func(one: Dictionary, two: Dictionary) -> bool: return one.from < two.from)
	return holes


## Draws the windows of one floor. The floor and the building's number go in UV, as for
## walls, and the place in windows.png in UV2. Closed ones are a picture on both faces of
## the wall. Open ones have a frame as deep as the wall, and their panes go in `glass`.
static func draw(builder: MeshBuilder, glass: MeshBuilder, windows: Array, id: int, level: int) -> void:
	var tag := Vector2(level, id)
	for window: Dictionary in windows:
		if window.look == "hole":
			continue
		var kind: Dictionary = KINDS[window.kind]
		var size := Vector2(kind.width, kind.top - kind.bottom) * PIXELS
		var picture := Rect2(Vector2(LOOKS.find(window.look) * COLUMN, kind.row) / PICTURE_SIZE, size / PICTURE_SIZE)
		var bottom: float = level * HousePlan.FLOOR_HEIGHT + kind.bottom
		if window.open:
			_add_frame(builder, window, bottom, tag, picture)
			# Nearer the outside than the middle of the wall.
			builder.color = LIT_THROUGH if window.kind == "pointed" and window.look != "broken" else SEEN_THROUGH
			_add_picture(builder, window, window.out, PANE_OUT, bottom, tag, picture)
			builder.color = Color.WHITE
			if not is_opaque(window.kind, window.look):
				_add_picture(glass, window, window.out, PANE_OUT, bottom, tag, picture)
		for side: float in [1.0, -1.0]:
			var out: Vector2 = window.out * side
			if not window.open:
				_add_face(builder, window, out, bottom, tag, picture)
			_add_sill(builder, window.a, window.b, out, bottom, tag, picture)


## Draws the windows of a floor high up as pictures and nothing more, for as long as nobody
## is up there. They stand out a little further than the frames of real ones do, or from far
## below they would flicker with the stone around them.
static func draw_flat(builder: MeshBuilder, windows: Array, id: int, level: int) -> void:
	for window: Dictionary in windows:
		var kind: Dictionary = KINDS[window.kind]
		var picture := Rect2(Vector2(LOOKS.find(window.look) * COLUMN, kind.row) / PICTURE_SIZE, Vector2(kind.width, kind.top - kind.bottom) * PIXELS / PICTURE_SIZE)
		_add_picture(builder, window, window.out, MapChunk.WALL_THICKNESS / 2.0 + FLAT_OUT, level * HousePlan.FLOOR_HEIGHT + kind.bottom, Vector2(level + MapChunk.EMPTY, id), picture)


## The corners of a window (see shape_of()) in the world, this far out from the middle of
## the wall.
static func _corners(window: Dictionary, bottom: float, out: Vector2, inset := 0.0) -> Array:
	var along: Vector2 = window.a.direction_to(window.b)
	return Array(shape_of(KINDS[window.kind], inset)).map(func(corner: Vector2) -> Vector3:
		var at: Vector2 = window.a + along * corner.x + out
		return Vector3(at.x, bottom + corner.y, at.y))


## A frame round a hole in the wall, standing out from both of its faces.
static func _add_frame(builder: MeshBuilder, window: Dictionary, bottom: float, tag: Vector2, picture: Rect2) -> void:
	var deep := Vector3(window.out.x, 0, window.out.y) * (MapChunk.WALL_THICKNESS / 2.0 + FRAME_OUT)
	# A hair past the hole, or light shows between the two.
	var outer := _corners(window, bottom, Vector2.ZERO, -0.01)
	var inner := _corners(window, bottom, Vector2.ZERO, FRAME_WIDTH)
	var paint := _paint(picture)
	for i in outer.size():
		var j := (i + 1) % outer.size()
		var way: Vector3 = _way_out(outer, i, deep)
		for side: float in [1.0, -1.0]:
			var out := deep * side
			_add_quad(builder, [outer[i] + out, outer[j] + out, inner[j] + out, inner[i] + out], out.normalized(), tag, paint)
		_add_quad(builder, [outer[i] + deep, outer[j] + deep, outer[j] - deep, outer[i] - deep], way, tag, paint)
		_add_quad(builder, [inner[i] + deep, inner[j] + deep, inner[j] - deep, inner[i] - deep], -way, tag, paint)


## The way out of a window's shape through the side after its corner `i`.
static func _way_out(corners: Array, i: int, deep: Vector3) -> Vector3:
	var way: Vector3 = (corners[(i + 1) % corners.size()] - corners[i]).cross(deep).normalized()
	var middle: Vector3 = corners.reduce(func(sum: Vector3, corner: Vector3) -> Vector3: return sum + corner) / corners.size()
	return way if way.dot(corners[i] - middle) > 0.0 else -way


## The window's picture, in its shape, this far out from the middle of the wall.
static func _add_picture(builder: MeshBuilder, window: Dictionary, out: Vector2, reach: float, bottom: float, tag: Vector2, picture: Rect2) -> void:
	var kind: Dictionary = KINDS[window.kind]
	var corners := _corners(window, bottom, out * reach)
	var size := Vector2(kind.width, kind.top - kind.bottom)
	var places := Array(shape_of(kind)).map(func(corner: Vector2) -> Vector2:
		return picture.position + Vector2(corner.x, size.y - corner.y) / size * picture.size)
	var normal := Vector3(out.x, 0, out.y)
	var turned: bool = (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) > 0.0
	for i in range(2, corners.size()):
		for k: int in [0, i, i - 1] if turned else [0, i - 1, i]:
			_add_corner(builder, corners[k], normal, tag, places[k])


## The same for something all in the color of the frame, that of the picture's first pixel.
static func _paint(picture: Rect2) -> Array:
	var spot := picture.position + Vector2(1.5, 1.5) / PICTURE_SIZE
	return [spot, spot, spot, spot]


## A closed window on one face of the wall, with the top and sides of its frame.
static func _add_face(builder: MeshBuilder, window: Dictionary, out: Vector2, bottom: float, tag: Vector2, picture: Rect2) -> void:
	var face := MapChunk.WALL_THICKNESS / 2.0
	_add_picture(builder, window, out, face + FRAME_OUT, bottom, tag, picture)
	var near := _corners(window, bottom, out * face)
	var far := _corners(window, bottom, out * (face + FRAME_OUT))
	for i in range(1, near.size()):
		var j := (i + 1) % near.size()
		_add_quad(builder, [far[i], far[j], near[j], near[i]], _way_out(near, i, Vector3(out.x, 0, out.y)), tag, _paint(picture))


static func _add_sill(builder: MeshBuilder, a: Vector2, b: Vector2, out: Vector2, top: float, tag: Vector2, picture: Rect2) -> void:
	var past := (b - a).normalized() * SILL_PAST
	var near := out * MapChunk.WALL_THICKNESS / 2.0
	var far := near + out * SILL_OUT
	builder.add_block([a - past + far, b + past + far, b + past + near, a - past + near], top - SILL_HEIGHT, top, tag, _paint(picture)[0])


## A flat piece facing along `normal`, whichever way round its corners are.
static func _add_quad(builder: MeshBuilder, corners: Array, normal: Vector3, tag: Vector2, uv2s: Array) -> void:
	var turned: bool = (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) > 0.0
	for i: int in [0, 2, 1, 0, 3, 2] if turned else [0, 1, 2, 0, 2, 3]:
		_add_corner(builder, corners[i], normal, tag, uv2s[i])


static func _add_corner(builder: MeshBuilder, corner: Vector3, normal: Vector3, tag: Vector2, uv2: Vector2) -> void:
	builder.vertices.append(corner)
	builder.normals.append(normal)
	builder.colors.append(builder.color)
	builder.uvs.append(tag)
	builder.uv2s.append(uv2)
