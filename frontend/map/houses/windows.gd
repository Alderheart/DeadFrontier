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
## Wall kept free at a corner, beside a doorway, and beside an inner wall.
const CORNER_GAP := 0.35
const ROOM_GAP := 0.25
## An upstairs window this close to being right above one below moves there.
const LINE_UP := 0.9
const STEP := 0.2

## The columns of windows.png, and how common each is among a house's windows. The
## first three are what a house has; the others are what happened to it since.
const LOOKS := ["plain", "curtains", "blinds", "broken", "boarded"]
const BROKEN := 0.1
const BOARDED := 0.07
## Pixels to a world unit, and the width of a column.
const PIXELS := 32.0
const COLUMN := 96
const PICTURE_SIZE := Vector2(480, 148)
## How far the frame and the sill stand out from the wall, and how wide the frame is.
const FRAME_OUT := 0.06
const FRAME_WIDTH := 0.125
const PANE_OUT := 0.04
const SILL_OUT := 0.17
const SILL_HEIGHT := 0.1
const SILL_PAST := 0.08
## The vertex color that tells windows.gdshader to leave out the glass.
const SEEN_THROUGH := Color.BLACK


## The windows of one floor of a house, along `walls`, its outer walls there.
## `below` holds those of the ground floor, to line up with.
static func place(world: WorldMap, id: int, level: int, walls: Array[Dictionary], below: Array) -> Array[Dictionary]:
	var plan := world.plan_of(id)
	var found: Array[Dictionary] = []
	# Each part of each room, with a box around it to look there first.
	var parts := []
	for room: Dictionary in plan.levels[level].rooms if plan else []:
		for part: PackedVector2Array in room.parts:
			parts.append([WorldMap._bounds_of(part), part, room.type])
	for wall in walls:
		var a: Vector2 = wall.a
		var length := a.distance_to(wall.b)
		if length < KINDS.small.width + CORNER_GAP * 2.0:
			continue
		var along: Vector2 = (wall.b - a) / length
		var out := along.orthogonal()
		if Geometry2D.is_point_in_polygon((a + wall.b) / 2.0 + out * 0.05, world.buildings[id]):
			out = -out
		for stretch: Dictionary in _stretches(parts, wall, length, along, out):
			var rule: Array = NO_ROOMS if plan == null else ROOMS.get(stretch.type, [])
			if rule.is_empty():
				continue
			var kind: String = rule[0]
			var room: float = stretch.to - stretch.from
			if kind == "wide" and room < KINDS.wide.width:
				kind = "sash"
			if kind == "sash" and room < KINDS.sash.width:
				kind = "small"
			var width: float = KINDS[kind].width
			if room < width:
				continue
			var count := clampi(roundi(room / rule[1]), 1, mini(rule[2], floori(room / (width + ROOM_GAP * 2.0)) + 1))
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
		if stretches.is_empty() or not is_same(here, last):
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
static func dress(windows: Array, level: int, seed_value: int, rooms: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "windows"])
	# One household, so mostly one taste.
	var usual := rng.randi_range(0, 2)
	rng.seed = hash([seed_value, "windows", level])
	return windows.map(func(window: Dictionary) -> Dictionary:
		var luck := rng.randf()
		var other := rng.randi_range(0, 2)
		var look := 4 if luck < BOARDED else 3 if luck < BOARDED + BROKEN else usual if luck < 0.75 else other
		return window.merged({ "look": LOOKS[look], "open": rooms and LOOKS[look] != "boarded" }))


## The holes in a piece of a wall on one floor, from its start to its end, as { "a", "b",
## "bottom", "top", "look" }.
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
				"bottom": floor_at + kind.bottom, "top": floor_at + kind.top, "look": window.look })
	holes.sort_custom(func(one: Dictionary, two: Dictionary) -> bool: return one.from < two.from)
	return holes


## Draws the windows of one floor. The floor and the building's number go in UV, as for
## walls, and the place in windows.png in UV2. Closed ones are a picture on both faces of
## the wall. Open ones have a frame as deep as the wall, and their panes go in `glass`.
static func draw(builder: MeshBuilder, glass: MeshBuilder, windows: Array, id: int, level: int) -> void:
	var floor_at := level * HousePlan.FLOOR_HEIGHT
	var tag := Vector2(level, id)
	for window: Dictionary in windows:
		var kind: Dictionary = KINDS[window.kind]
		var size := Vector2(kind.width, kind.top - kind.bottom) * PIXELS
		var picture := Rect2(Vector2(LOOKS.find(window.look) * COLUMN, kind.row) / PICTURE_SIZE, size / PICTURE_SIZE)
		var bottom: float = floor_at + kind.bottom
		var top: float = floor_at + kind.top
		if window.open:
			_add_frame(builder, window, bottom, top, tag, picture)
			var normal := Vector3(window.out.x, 0, window.out.y)
			# Off the middle of the wall, where what dims the inside is drawn (see building_darkness.gdshader).
			var pane := _upright(window.a + window.out * PANE_OUT, window.b + window.out * PANE_OUT, bottom, top)
			var ends := _ends(picture)
			builder.color = SEEN_THROUGH
			_add_quad(builder, pane, normal, tag, ends)
			builder.color = Color.WHITE
			if window.look != "blinds":
				_add_quad(glass, pane, normal, tag, ends)
		for side: float in [1.0, -1.0]:
			var out: Vector2 = window.out * side
			if not window.open:
				_add_face(builder, window.a, window.b, out, bottom, top, tag, picture)
			_add_sill(builder, window.a, window.b, out, bottom, tag, picture)


## A frame round a hole in the wall, standing out from both of its faces.
static func _add_frame(builder: MeshBuilder, window: Dictionary, bottom: float, top: float, tag: Vector2, picture: Rect2) -> void:
	var along: Vector2 = window.a.direction_to(window.b)
	var deep := Vector3(window.out.x, 0, window.out.y) * (MapChunk.WALL_THICKNESS / 2.0 + FRAME_OUT)
	# A hair past the hole, or light shows between the two.
	var outer := _upright(window.a - along * 0.01, window.b + along * 0.01, bottom - 0.01, top + 0.01)
	var inner := _upright(window.a + along * FRAME_WIDTH, window.b - along * FRAME_WIDTH, bottom + FRAME_WIDTH, top - FRAME_WIDTH)
	var across := Vector3(along.x, 0, along.y)
	var ways := [Vector3.DOWN, across, Vector3.UP, -across]
	var paint := _paint(picture)
	for i in 4:
		var j := (i + 1) % 4
		for side: float in [1.0, -1.0]:
			var out := deep * side
			_add_quad(builder, [outer[i] + out, outer[j] + out, inner[j] + out, inner[i] + out], out.normalized(), tag, paint)
		_add_quad(builder, [outer[i] + deep, outer[j] + deep, outer[j] - deep, outer[i] - deep], ways[i], tag, paint)
		_add_quad(builder, [inner[i] + deep, inner[j] + deep, inner[j] - deep, inner[i] - deep], -ways[i], tag, paint)


## The corners of an upright rectangle: along the bottom and back along the top.
static func _upright(a: Vector2, b: Vector2, bottom: float, top: float) -> Array:
	return [Vector3(a.x, bottom, a.y), Vector3(b.x, bottom, b.y), Vector3(b.x, top, b.y), Vector3(a.x, top, a.y)]


## The places in windows.png that go with those corners.
static func _ends(picture: Rect2) -> Array:
	return [Vector2(picture.position.x, picture.end.y), picture.end, Vector2(picture.end.x, picture.position.y), picture.position]


## The same for something all in the color of the frame, that of the picture's first pixel.
static func _paint(picture: Rect2) -> Array:
	var spot := picture.position + Vector2(1.5, 1.5) / PICTURE_SIZE
	return [spot, spot, spot, spot]


static func _add_face(builder: MeshBuilder, a: Vector2, b: Vector2, out: Vector2, bottom: float, top: float, tag: Vector2, picture: Rect2) -> void:
	var face := MapChunk.WALL_THICKNESS / 2.0
	var near := _upright(a + out * face, b + out * face, bottom, top)
	var far := _upright(a + out * (face + FRAME_OUT), b + out * (face + FRAME_OUT), bottom, top)
	var along := a.direction_to(b)
	_add_quad(builder, far, Vector3(out.x, 0, out.y), tag, _ends(picture))
	# The frame's top and sides.
	_add_quad(builder, [far[3], far[2], near[2], near[3]], Vector3.UP, tag, _paint(picture))
	_add_quad(builder, [far[0], far[3], near[3], near[0]], Vector3(-along.x, 0, -along.y), tag, _paint(picture))
	_add_quad(builder, [far[1], far[2], near[2], near[1]], Vector3(along.x, 0, along.y), tag, _paint(picture))


static func _add_sill(builder: MeshBuilder, a: Vector2, b: Vector2, out: Vector2, top: float, tag: Vector2, picture: Rect2) -> void:
	var past := (b - a).normalized() * SILL_PAST
	var near := out * MapChunk.WALL_THICKNESS / 2.0
	var far := near + out * SILL_OUT
	builder.add_block([a - past + far, b + past + far, b + past + near, a - past + near], top - SILL_HEIGHT, top, tag, _paint(picture)[0])


## A flat piece facing along `normal`, whichever way round its corners are.
static func _add_quad(builder: MeshBuilder, corners: Array, normal: Vector3, tag: Vector2, uv2s: Array) -> void:
	var turned: bool = (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) > 0.0
	for i: int in [0, 2, 1, 0, 3, 2] if turned else [0, 1, 2, 0, 2, 3]:
		builder.vertices.append(corners[i])
		builder.normals.append(normal)
		builder.colors.append(builder.color)
		builder.uvs.append(tag)
		builder.uv2s.append(uv2s[i])
