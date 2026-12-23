class_name Furniture
extends RefCounted
## Furnishes one building: where every table, bed and couch goes, by the kind and
## size of its rooms. The same plan and seed always give the same furniture.
##
## How a room is furnished:
## 1. Its biggest part is turned so its walls line up with the axes, and the
##    space in front of every doorway is kept clear.
## 2. Arrangements are tried from the best to the smallest: a couch facing the
##    TV, a bed with its head to a wall, a table in the middle.
## 3. One is only kept if people can still walk from each doorway to the rest of
##    the room around it.
## Everything here is measured in the models' own units. SIZE says how much bigger
## the game draws them, so all furniture can be resized with that one number.
##
## A room that nothing fits in stays empty. To furnish another kind of room, add
## it to ROOMS and write an arrangement like _furnish_bedroom().

## The arrangement each kind of room gets. The others stay empty.
const ROOMS := {
	"living": "_furnish_living", "family": "_furnish_living", "dining": "_furnish_dining",
	"bedroom": "_furnish_bedroom", "main_bedroom": "_furnish_bedroom",
	"half_bath": "_furnish_bathroom", "bath": "_furnish_bathroom", "ensuite": "_furnish_bathroom",
}
## World units per unit of the models. Mark found them 10% too small.
const SIZE := 1.1
const CLOTH := ["8c3b32", "3f5f7d", "56704a", "b08a4a", "6b4c70", "7d7468", "a9a397", "3d4650", "9c5a3c", "4f7a78", "c2b49a", "5a3d2e"]
const WOODS := ["ffffff", "d8b48c", "b58a68", "8a6a55", "f0d9b8"]

# Sizes as made by tools/make_furniture.gd.
const SEAT := 0.78
const ARM := 0.2
const COUCH_DEPTH := 0.95
const TV_DEPTH := 0.42
## [piece, length, width, chairs on each long side, chairs at the ends]
const TABLES := [["Table8", 3.0, 1.2, 3, 1], ["Table6", 2.2, 1.1, 2, 1], ["Table4", 1.5, 1.0, 1, 1], ["Table4", 1.5, 1.0, 1, 0]]

## From the middle of a wall to where furniture may start.
const WALL_GAP := 0.18 / SIZE
## How far into the room a doorway is kept clear.
const DOOR_CLEAR := 1.5 / SIZE
## People need this much from their middle to anything solid.
const WALKER := 0.66 / SIZE
## The space people get beside a table, or behind a couch away from the wall.
const LANE := 1.4 / SIZE
const GRID := 0.4 / SIZE

## One entry per floor: { "pieces": [{ "kind", "at", "turn", "tint" }], "solids":
## [{ "at", "half", "turn", "height" }] }. `turn` is about the Y axis, and turn 0
## faces -Z, as with StreetObjects.
var levels: Array[Dictionary] = []

## The triangles of each piece, read from the model once.
static var _parts := {}

var _rng := RandomNumberGenerator.new()
var _turn := 0.0
var _wood := Color.WHITE
## Rooms still to do: [level, room].
var _to_do: Array = []
var _walls: Array = []

# The room being furnished, turned by -_turn and measured in the models' units.
var _shape: PackedVector2Array
## The part of it between the walls.
var _inner: Rect2
## Kept clear for doorways, and where someone stands who comes in by each.
var _clear: Array[Rect2] = []
var _entries: PackedVector2Array
var _solids: Array[Rect2] = []


## `walls` holds the walls of each floor, as WorldMap.walls_on() gives them. Call
## work() until it returns true.
func _init(plan: HousePlan, walls: Array, seed_value: int) -> void:
	_rng.seed = seed_value
	_turn = plan.turn
	_walls = walls
	_wood = Color(WOODS[_rng.randi_range(0, WOODS.size() - 1)])
	for level in plan.levels.size():
		levels.append({ "pieces": [], "solids": [] })
		for room: Dictionary in plan.levels[level].rooms:
			if ROOMS.has(room.type):
				_to_do.append([level, room])


## Furnishes the next room, a millisecond or so. True when all are done.
func work() -> bool:
	if _to_do.is_empty():
		return true
	var next: Array = _to_do.pop_front()
	var level: int = next[0]
	var room: Dictionary = next[1]
	if _look_at(room, level):
		var pieces: Array = call(ROOMS[room.type], room)
		for piece: Dictionary in pieces:
			piece.at = piece.at.rotated(_turn) * SIZE
			piece.turn -= _turn
			levels[level].pieces.append(piece)
		for solid in _solids:
			levels[level].solids.append({ "at": solid.get_center().rotated(_turn) * SIZE, "half": solid.size / 2.0 * SIZE, "turn": -_turn, "height": 0.9 * SIZE })
	return _to_do.is_empty()


## True when a spot is inside or this close to something solid.
func blocks(spot: Vector2, level: int, margin: float) -> bool:
	if level >= levels.size():
		return false
	for solid: Dictionary in levels[level].solids:
		var off: Vector2 = (spot - solid.at).rotated(solid.turn).abs() - solid.half
		if off.max(Vector2.ZERO).length() < margin:
			return true
	return false


# --- The room ---

## Measures a room. False when it is too odd to furnish.
func _look_at(room: Dictionary, level: int) -> bool:
	_shape = PackedVector2Array()
	_clear.clear()
	_entries = PackedVector2Array()
	_solids.clear()
	for part: PackedVector2Array in room.parts:
		if _shape.is_empty() or WorldMap._area(part) > WorldMap._area(_shape):
			_shape = part
	var turned := Transform2D(-_turn, Vector2.ZERO).scaled(Vector2.ONE / SIZE)
	_shape = turned * _shape
	_inner = WorldMap._bounds_of(_shape).grow(-WALL_GAP)
	if _inner.size.x < 1.8 or _inner.size.y < 1.8:
		return false
	for wall: Dictionary in _walls[level]:
		if not wall.door:
			continue
		var at: Vector2 = wall.door_at.rotated(-_turn) / SIZE
		if not _inner.grow(1.0).has_point(at):
			continue
		var out: Vector2 = (wall.b - wall.a).rotated(-_turn).orthogonal().normalized()
		for side: float in [-1.0, 1.0]:
			if not Geometry2D.is_point_in_polygon(at + out * side * 0.4 / SIZE, _shape):
				continue
			var half: float = (wall.get("door_width", WorldMap.DOOR_WIDTH) / 2.0 + 0.15) / SIZE
			var along := out.orthogonal() * half
			_keep_clear(at, along, out * side)
	# The rest of the room is reached through its biggest part, so the way there
	# is kept clear like a doorway.
	for part: PackedVector2Array in room.parts:
		var other := turned * part
		var size := WorldMap._bounds_of(other).size
		if other == _shape or minf(size.x, size.y) < WALKER * 2.0:
			continue
		for grown in Geometry2D.offset_polygon(other, 0.05):
			for touching in Geometry2D.intersect_polygons(grown, _shape):
				var border := WorldMap._bounds_of(touching)
				if maxf(border.size.x, border.size.y) < WALKER * 2.0:
					continue
				var at := border.get_center()
				var inward := Vector2.RIGHT if border.size.x < border.size.y else Vector2.DOWN
				if inward.dot(_inner.get_center() - at) < 0.0:
					inward = -inward
				_keep_clear(at, inward.orthogonal() * minf(maxf(border.size.x, border.size.y) / 2.0, WALKER * 1.4), inward)
	return true


## Keeps the floor in front of an opening clear. `along` reaches from its middle
## to its end, and `inward` points into the room.
func _keep_clear(at: Vector2, along: Vector2, inward: Vector2) -> void:
	var far := inward * DOOR_CLEAR
	_clear.append(Rect2(at + along, Vector2.ZERO).expand(at - along).expand(at + along + far).expand(at - along + far))
	_entries.append(at + inward * 0.75 / SIZE)


## True when something solid can stand there: in the room, off the walls, out of
## doorways and clear of the rest.
func _fits(solid: Rect2) -> bool:
	if not _inner.grow(0.01).encloses(solid):
		return false
	for other in _clear:
		if other.intersects(solid):
			return false
	for other in _solids:
		if other.intersects(solid):
			return false
	var around := solid.grow(WALL_GAP - 0.03 / SIZE)
	for corner: Vector2 in [around.position, around.end, Vector2(around.position.x, around.end.y), Vector2(around.end.x, around.position.y)]:
		if not Geometry2D.is_point_in_polygon(corner, _shape):
			return false
	return true


## Puts some solid things in the room if they fit and leave room to walk.
func _put(solids: Array[Rect2]) -> bool:
	for solid in solids:
		if not _fits(solid):
			return false
	var before := _solids.duplicate()
	_solids.append_array(solids)
	if _can_walk():
		return true
	_solids = before
	return false


## True when every doorway leads to all the open floor, so nobody starts in
## a corner they cannot leave.
func _can_walk() -> bool:
	var floor_space := _inner.grow(WALL_GAP - WALKER)
	if not floor_space.has_area():
		return true
	var step := maxf(GRID, sqrt(floor_space.get_area() / 500.0))
	var columns := floori(floor_space.size.x / step) + 1
	var rows := floori(floor_space.size.y / step) + 1
	var open := PackedByteArray()
	open.resize(columns * rows)
	open.fill(1)
	for solid in _solids:
		var low := ((solid.position - Vector2.ONE * WALKER - floor_space.position) / step).ceil()
		var high := ((solid.end + Vector2.ONE * WALKER - floor_space.position) / step).floor()
		for y in range(maxi(int(low.y), 0), mini(int(high.y), rows - 1) + 1):
			for x in range(maxi(int(low.x), 0), mini(int(high.x), columns - 1) + 1):
				open[y * columns + x] = 0
	var free := open.count(1)
	var starts := PackedInt32Array()
	for entry in _entries:
		var cell := ((entry - floor_space.position) / step).round().clamp(Vector2.ZERO, Vector2(columns - 1, rows - 1))
		var index := int(cell.y) * columns + int(cell.x)
		if open[index] == 0:
			return false
		starts.append(index)
	if starts.is_empty():
		return true
	var queue := PackedInt32Array([starts[0]])
	open[starts[0]] = 2
	var next := 0
	while next < queue.size():
		var here := queue[next]
		next += 1
		var x := here % columns
		for other: int in [here - 1 if x > 0 else -1, here + 1 if x < columns - 1 else -1, here - columns, here + columns]:
			if other >= 0 and other < open.size() and open[other] == 1:
				open[other] = 2
				queue.append(other)
	for start in starts:
		if open[start] != 2:
			return false
	return queue.size() >= free


# --- Arrangements ---
# Each returns its pieces, in the turned room. A "spot" is a place to put a group
# of pieces: its middle, and the way it faces. In a group, -Y is ahead.

## A piece in a group standing at `spot` and facing `ahead`.
func _piece(kind: String, spot: Vector2, ahead: Vector2, offset: Vector2, turn := 0.0, tint := Color.WHITE) -> Dictionary:
	var facing := -PI / 2.0 - ahead.angle()
	return { "kind": kind, "at": spot + offset.rotated(-facing), "turn": facing + turn, "tint": tint }


## A box in a group, from its low to its high corner.
static func _box(spot: Vector2, ahead: Vector2, low: Vector2, high: Vector2) -> Rect2:
	var by := ahead.angle() + PI / 2.0
	return Rect2(spot + low.rotated(by), Vector2.ZERO).expand(spot + high.rotated(by))


## How far the room reaches along a way: x for across it, y for along it.
func _reach(ahead: Vector2) -> Vector2:
	return _inner.size if absf(ahead.y) > 0.5 else Vector2(_inner.size.y, _inner.size.x)


## The middle of the wall behind someone who faces `ahead`, `slide` along it.
func _at_wall(ahead: Vector2, slide: float) -> Vector2:
	return _inner.get_center() - ahead * _reach(ahead).y / 2.0 + ahead.rotated(PI / 2.0) * slide


## Every way to stand something `wide` against a wall: [ahead, slide], those
## with the lowest `cost` first. Cost takes (slide from -1 to 1).
func _wall_spots(wide: float, cost: Callable, slides: Array = [0.0, -0.5, 0.5, -1.0, 1.0]) -> Array:
	var spots := []
	for quarter in 4:
		var ahead := Vector2.UP.rotated(quarter * PI / 2.0).round()
		var spare := (_reach(ahead).x - wide) / 2.0
		if spare < 0.0:
			continue
		var bias := _rng.randf()
		for slide: float in slides if spare > 0.2 else [0.0]:
			spots.append([ahead, slide * spare, cost.call(slide) + bias])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	return spots


func _cloth() -> Color:
	return Color(CLOTH[_rng.randi_range(0, CLOTH.size() - 1)]).lightened(0.35)


## A bed with its head to a wall, and a nightstand on each side if there is room.
func _furnish_bedroom(room: Dictionary) -> Array:
	var big: bool = room.type == "main_bedroom" or _inner.get_area() > 40.0
	const STAND := 0.62
	var tint := _cloth()
	var sizes: Array = [["Double", 1.9], ["Single", 1.23]] if big else [["Single", 1.23]]
	for size: Array in sizes:
		var double: bool = size[0] == "Double"
		var half: float = size[1] / 2.0
		for stands: int in [2, 1, 0] if double else [1, 0]:
			# A big bed stands in the middle of a wall, a small one in a corner.
			var spots := _wall_spots(half * 2.0 + STAND * stands, func(slide: float) -> float: return absf(slide) * 1.2 if double else 1.0 - absf(slide))
			for spot: Array in spots:
				var ahead: Vector2 = spot[0]
				var slides: float = spot[1]
				var hand := 1.0 if slides < 0.0 else -1.0
				# With one nightstand it stands on the side away from the corner.
				var shift := -hand * STAND / 2.0 if stands == 1 else 0.0
				var at := _at_wall(ahead, slides + shift) + ahead * 1.12
				var wide := Vector2(half + (STAND if stands == 2 or (stands == 1 and hand < 0.0) else 0.0), half + (STAND if stands == 2 or (stands == 1 and hand > 0.0) else 0.0))
				var solids: Array[Rect2] = [_box(at, ahead, Vector2(-half, -1.12), Vector2(half, 1.12))]
				if stands > 0:
					solids.append(_box(at, ahead, Vector2(-wide.x, 0.62), Vector2(wide.y, 1.12)))
				# The two boxes of one group may overlap, so they are tried as one.
				if not _fits(solids[0]) or not _put(solids):
					continue
				var pieces := [_piece("Bed" + size[0], at, ahead, Vector2.ZERO, 0.0, _wood), _piece("Mattress" + size[0], at, ahead, Vector2.ZERO), _piece("Cover" + size[0], at, ahead, Vector2.ZERO, 0.0, tint)]
				var lamp := "Nightstand" if _rng.randf() < 0.75 else "NightstandPlain"
				for side: float in [-1.0, 1.0]:
					if stands == 2 or (stands == 1 and side == hand):
						pieces.append(_piece(lamp, at, ahead, Vector2(side * (half + STAND / 2.0), 0.86), 0.0, _wood))
				return pieces
	return []


## Each fixture in a bathroom: how wide it is, how deep, and whether it likes a corner.
const FIXTURES := {
	"Shower": [1.0, 1.0, true], "Toilet": [0.62, 0.74, false], "SinkCabinet": [0.94, 0.52, false], "SinkPedestal": [0.62, 0.46, false],
}
const SLIDES := [0.0, -0.3, 0.3, -0.65, 0.65, -1.0, 1.0]


## Sink, toilet and, except in a half bath, a shower, each with its back to a
## wall and room to use it. A tight bathroom gets a smaller sink.
func _furnish_bathroom(room: Dictionary) -> Array:
	var sinks := ["SinkCabinet", "SinkPedestal"]
	if room.type == "half_bath" and _rng.randf() < 0.6:
		sinks = ["SinkPedestal"]
	for sink: String in sinks:
		var wanted := ["Toilet", sink]
		if room.type != "half_bath":
			wanted.push_front("Shower")
		var tries := [0]
		var spots := {}
		for kind: String in wanted:
			var corner: bool = FIXTURES[kind][2]
			spots[kind] = _wall_spots(FIXTURES[kind][0], func(slide: float) -> float: return 2.0 - absf(slide) * 2.0 if corner else 0.0, SLIDES)
		var pieces := _fit_fixtures(wanted, spots, tries)
		if not pieces.is_empty():
			return pieces
	return []


## Places the first fixture wanted, then the others around it, going back to
## another spot when they do not all fit. `tries` holds how many were tried.
func _fit_fixtures(wanted: Array, spots: Dictionary, tries: Array) -> Array:
	var kind: String = wanted[0]
	var size: Array = FIXTURES[kind]
	for spot: Array in spots[kind]:
		if tries[0] > 60:
			break
		var ahead: Vector2 = spot[0]
		var at: Vector2 = _at_wall(ahead, spot[1]) + ahead * size[1] / 2.0
		var solid: Rect2 = _box(at, ahead, Vector2(-size[0] / 2.0, -size[1] / 2.0), Vector2(size[0] / 2.0, size[1] / 2.0))
		# Where someone stands to use it.
		var front: Rect2 = _box(at, ahead, Vector2(-0.25, -size[1] / 2.0 - 0.5), Vector2(0.25, -size[1] / 2.0 - 0.02))
		if not _fits(solid) or not _inner.encloses(front) or _solids.any(func(other: Rect2) -> bool: return other.intersects(front)):
			continue
		tries[0] += 1
		if not _put([solid] as Array[Rect2]):
			continue
		_clear.append(front)
		var pieces := [_piece(kind, at, ahead, Vector2.ZERO)]
		if wanted.size() == 1:
			return pieces
		var others := _fit_fixtures(wanted.slice(1), spots, tries)
		if not others.is_empty():
			return pieces + others
		_clear.pop_back()
		_solids.pop_back()
	return []


## A table in the middle of the room, along it, with chairs all round.
func _furnish_dining(_room: Dictionary) -> Array:
	var ahead := Vector2.UP if _inner.size.x >= _inner.size.y else Vector2.RIGHT
	var chair := "ChairSlats" if _rng.randf() < 0.5 else "ChairPanel"
	for table: Array in TABLES:
		var half := Vector2(table[1] / 2.0 + (0.42 if table[4] else 0.0), table[2] / 2.0 + 0.42)
		var spare := _reach(ahead) / 2.0 - half
		if spare.x < LANE or spare.y < LANE:
			if table[1] > 1.5 or minf(spare.x, spare.y) < 0.0:
				continue
		for off: Vector2 in [Vector2.ZERO, Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
			var at := _inner.get_center() + (off * spare * 0.8).rotated(ahead.angle() + PI / 2.0)
			if not _put([_box(at, ahead, -half, half)] as Array[Rect2]):
				continue
			var pieces := [_piece(table[0], at, ahead, Vector2.ZERO, 0.0, _wood)]
			for side: float in [-1.0, 1.0]:
				var turn := 0.0 if side > 0.0 else PI
				for i: int in table[3]:
					var x: float = (i - (table[3] - 1) / 2.0) * table[1] / table[3] * 0.95
					pieces.append(_piece(chair, at, ahead, Vector2(x, side * (table[2] / 2.0 + _pulled_out())), turn + _rng.randf_range(-0.12, 0.12), _wood))
				if table[4]:
					pieces.append(_piece(chair, at, ahead, Vector2(side * (table[1] / 2.0 + _pulled_out()), 0.0), (PI / 2.0 if side > 0.0 else -PI / 2.0) + _rng.randf_range(-0.12, 0.12), _wood))
			return pieces
	return []


func _pulled_out() -> float:
	return _rng.randf_range(0.02, 0.14)


## A TV against a wall and a couch facing it: against the wall across from it, or
## out in the room when that is too far. Big rooms get a corner couch or an
## armchair too.
func _furnish_living(_room: Dictionary) -> Array:
	var look := { "style": _rng.randi_range(0, 2), "tint": _cloth() }
	var extra: String = ["corner", "armchair", ""][_rng.randi_range(0, 2)]
	var spots := _wall_spots(2.0, func(slide: float) -> float: return absf(slide) * 1.5)
	for seats: int in [4, 3, 2]:
		var long := seats * SEAT + ARM * 2.0
		for more: String in [extra, ""] if not extra.is_empty() else [""]:
			for spot: Array in spots:
				var ahead: Vector2 = spot[0]
				var reach := _reach(ahead)
				var wide := long + (0.95 - ARM if more == "corner" else 1.6 if more == "armchair" else 0.0)
				# The couch takes at most two thirds of the room, or it looks crammed in.
				if long > reach.x * 0.68 or wide > reach.x:
					continue
				var gap := reach.y - TV_DEPTH - COUCH_DEPTH
				if gap < 1.6:
					continue
				if gap > 3.6:
					if gap - 2.8 < LANE:
						continue
					gap = 2.8
				var big := reach.x > 6.5 and seats > 2
				var screen := _at_wall(ahead, clampf(spot[1], -(reach.x - long) / 2.0, (reach.x - long) / 2.0))
				var tv := _box(screen, ahead, Vector2(-1.15 if big else -0.8, -TV_DEPTH), Vector2(1.15 if big else 0.8, 0.0))
				var couch := screen + ahead * (TV_DEPTH + gap + COUCH_DEPTH / 2.0)
				var hand := 1.0 if _rng.randf() < 0.5 else -1.0
				var made := _couch(couch, -ahead, seats, look, hand if more == "corner" else 0.0)
				if more == "armchair":
					var beside := couch - ahead * (0.475 + gap / 2.0) + ahead.orthogonal() * hand * (long / 2.0 + 0.2)
					var chair := _couch(beside, -ahead.orthogonal() * hand, 1, look, 0.0)
					made.pieces.append_array(chair.pieces)
					made.solids.append_array(chair.solids)
				var solids: Array[Rect2] = [tv]
				solids.append_array(made.solids)
				if _put(solids):
					var pieces: Array = made.pieces
					pieces.append(_piece("TvBig" if big else "TvSmall", screen, ahead, Vector2(0, -TV_DEPTH / 2.0), 0.0, _wood))
					return pieces
	# No room for both, so just somewhere to sit.
	for spot: Array in _wall_spots(SEAT * 2.0 + ARM * 2.0, func(slide: float) -> float: return absf(slide)):
		var made := _couch(_at_wall(spot[0], spot[1]) + spot[0] * COUCH_DEPTH / 2.0, spot[0], 2, look, 0.0)
		if _put(made.solids):
			return made.pieces
	return []


## A couch put together from its parts. `corner` is 1 to turn it at its right
## end, -1 at its left, and 0 for a straight one. { "pieces", "solids" }
func _couch(spot: Vector2, ahead: Vector2, seats: int, look: Dictionary, corner: float) -> Dictionary:
	var long := seats * SEAT + ARM * 2.0
	var half := COUCH_DEPTH / 2.0
	var pieces := []
	var solids: Array[Rect2] = [_box(spot, ahead, Vector2(-long / 2.0, -half), Vector2(long / 2.0, half))]
	var add := func(part: String, offset: Vector2, turn: float) -> void:
		pieces.append(_piece("Couch%s%d" % [part, look.style], spot, ahead, offset, turn, look.tint))
	if corner <= 0.0:
		add.call("Arm", Vector2(long / 2.0, 0), PI)
	if corner >= 0.0:
		add.call("Arm", Vector2(-long / 2.0, 0), 0.0)
	for i in seats:
		add.call("Seat", Vector2(-long / 2.0 + ARM + SEAT * i, 0), 0.0)
	if corner != 0.0:
		# The corner's middle, and the way its origin lies from there.
		var middle := corner * (long / 2.0 - ARM + half)
		var turn := 0.0 if corner > 0.0 else -PI / 2.0
		add.call("Corner", Vector2(middle, 0) - Vector2(half, 0).rotated(-turn), turn)
		# One seat more, turned to face across the first ones.
		if corner > 0.0:
			add.call("Seat", Vector2(middle, -half), PI / 2.0)
			add.call("Arm", Vector2(middle, -half - SEAT - ARM), -PI / 2.0)
		else:
			add.call("Seat", Vector2(middle, -half - SEAT), -PI / 2.0)
			add.call("Arm", Vector2(middle, -half - SEAT - ARM), -PI / 2.0)
		solids[0] = _box(spot, ahead, Vector2(-long / 2.0 if corner > 0.0 else middle - half, -half), Vector2(middle + half if corner > 0.0 else long / 2.0, half))
		solids.append(_box(spot, ahead, Vector2(middle - half, -half - SEAT - ARM), Vector2(middle + half, -half)))
	return { "pieces": pieces, "solids": solids }


# --- Building ---

## The outline on the ground of a solid thing, for navigation.
static func outline(solid: Dictionary) -> PackedVector2Array:
	var points := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		points.append(solid.at + (solid.half * corner).rotated(-solid.turn))
	return points


## One floor's furniture as one mesh, or null when there is none.
func mesh_of(level: int) -> ArrayMesh:
	if level >= levels.size() or levels[level].pieces.is_empty():
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var height := level * HousePlan.FLOOR_HEIGHT + 0.03
	for piece: Dictionary in levels[level].pieces:
		var part := _part(piece.kind)
		var turn := Basis(Vector3.UP, piece.turn)
		vertices.append_array(Transform3D(turn * SIZE, Vector3(piece.at.x, height, piece.at.y)) * part[0])
		normals.append_array(Transform3D(turn, Vector3.ZERO) * part[1])
		uvs.append_array(part[2])
		# Shaders get vertex colours as they are, and light is reckoned in linear ones.
		var tints := PackedColorArray()
		tints.resize(part[0].size())
		tints.fill(piece.tint.srgb_to_linear())
		colors.append_array(tints)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## [vertices, normals, uvs] of one piece, three to a triangle.
static func _part(kind: String) -> Array:
	if _parts.is_empty():
		_parts = StreetObjects.read_parts("res://map/houses/furniture.glb")
	return _parts[kind]
