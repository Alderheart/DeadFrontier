class_name HousePlan
extends RefCounted
## The inside of one house: its rooms, inner walls, doorways and stairs, on every
## floor. The rules are in HouseRules. The same outline, doors and seed always
## give the same plan.
##
## How a plan is made:
## 1. The house is turned to face the street, and its outline is cut into a main
##    block (the biggest rectangle that fits) and wings.
## 2. Several layouts of the main block are sketched: a hall from the front door
##    with rooms along both sides, or rooms opening off each other. Each is
##    scored against the rules and the best one is kept.
## 3. Upper floors are sketched the same way around the same hall and stairs.
## 4. Rooms are stretched to the real outline, then walls go between them, and
##    doorways join every room to the hall.
## A new way to lay out rooms only has to produce cells (step 2); the rest follows.

## World units. The next floor's walkway is this far above the last.
const FLOOR_HEIGHT := 3.6
## Rooms sharing less wall than this (real meters) cannot have a doorway.
const DOOR_ROOM := 1.2
const TOUCH := 0.03
## How far off a flight people walk before turning, to clear its railing. World units.
const END_CLEAR := 1.0

## One entry per floor, ground first:
## "rooms": [{ "type", "parts": Array[PackedVector2Array], "area" (real m2) }]
## "walls": inner walls, plus the outer ones on upper floors, like
##   WorldMap.walls_of() with "level" added
var levels: Array[Dictionary] = []
## Each flight: { "level": the floor it starts on, "foot_a", "foot_b": the ends
## of its bottom edge, "run": Vector2 from the bottom edge to the top edge,
## "rail_a", "rail_b": its open side }
var stairs: Array[Dictionary] = []
## How far the layout is from the rules. 0 is perfect.
var score := 0.0

var _solid: Array[Shape3D] = []
var _rng := RandomNumberGenerator.new()
## The outline and main block, in real meters, turned so the front is at the
## top (y smallest) for each of three ways to face.
var _views: Array[Dictionary] = []
var _floors := 1
var _outline: PackedVector2Array
var _outer_walls: Array[Dictionary]
## The floor being sketched, how often so far, and the best sketch of it.
var _level := 0
var _tries := 0
var _best := {}
var _ground := {}
var _failed := false


## Starts a plan. Call work() until it returns true, then check failed().
func _init(outline: PackedVector2Array, outer_walls: Array[Dictionary], floors: int, seed_value: int) -> void:
	_rng.seed = seed_value
	_floors = clampi(floors, 1, HouseRules.MAX_FLOORS)
	_outline = outline
	_outer_walls = outer_walls


## Does the next bit of planning, a millisecond or so. True when all done.
func work() -> bool:
	if _failed or levels.size() == _floors:
		return true
	if _views.is_empty():
		_failed = not _face_street(_outline, _outer_walls)
		return _failed
	if _tries < HouseRules.TRIES and not (_tries >= HouseRules.FEWEST_TRIES and _best.get("score", INF) < HouseRules.GOOD_ENOUGH):
		_tries += 1
		var drawn := _sketch_ground() if _level == 0 else _sketch_upper(_ground)
		if not drawn.is_empty():
			_judge(drawn, _best.get("score", INF))
			if _best.is_empty() or drawn.score < _best.score:
				_best = drawn
		return false
	if _best.is_empty():
		if _floors == 1:
			_failed = true
			return true
		_floors = 1 # no room for stairs
		_tries = 0
		return false
	if _level == 0:
		_ground = _best
	score += _best.score
	_finish(_best, _views[_best.view], _level, _outer_walls)
	_level += 1
	_tries = 0
	_best = {}
	return levels.size() == _floors


## True when the outline is too small or too odd to divide.
func failed() -> bool:
	return _failed


func room_at(spot: Vector2, level: int) -> Dictionary:
	if level < levels.size():
		for room: Dictionary in levels[level].rooms:
			for part: PackedVector2Array in room.parts:
				if Geometry2D.is_point_in_polygon(spot, part):
					return room
	return {}


## The height a person at `point` stands at: a floor, or partway up the stairs.
func height_at(point: Vector3) -> float:
	var best := clampi(roundi(point.y / FLOOR_HEIGHT), 0, levels.size() - 1) * FLOOR_HEIGHT
	var off := INF
	for flight in stairs:
		var climbed := climb(flight, Vector2(point.x, point.z))
		if climbed >= 0.0:
			var height: float = (flight.level + climbed) * FLOOR_HEIGHT
			if absf(height - point.y) < off:
				off = absf(height - point.y)
				best = height
	return best


## How far up a flight a spot is, from 0 to 1, or -1 when it is not on it.
static func climb(flight: Dictionary, spot: Vector2) -> float:
	var run: Vector2 = flight.run
	var width: Vector2 = flight.foot_b - flight.foot_a
	var from: Vector2 = spot - flight.foot_a
	var up := from.dot(run) / run.length_squared()
	var across := from.dot(width) / width.length_squared()
	return up if up >= 0.0 and up <= 1.0 and across >= 0.0 and across <= 1.0 else -1.0


## The flight a person at `point` is on, or an empty dictionary.
func flight_at(point: Vector3) -> Dictionary:
	for flight in stairs:
		var climbed := climb(flight, Vector2(point.x, point.z))
		if climbed >= 0.0 and absf((flight.level + climbed) * FLOOR_HEIGHT - point.y) < FLOOR_HEIGHT / 2.0:
			return flight
	return {}


## The flight between a floor and the next one up.
func flight_from(level: int) -> Dictionary:
	for flight in stairs:
		if flight.level == level:
			return flight
	return {}


## Where someone just off the end of a flight should walk before turning, or
## INF for anywhere else.
func off_stairs(spot: Vector2, level: int) -> Vector2:
	for flight in stairs:
		for top: bool in [false, true]:
			if flight.level + int(top) == level:
				var end := stairs_end(flight, top)
				if climb(flight, spot) < 0.0 and climb(flight, spot + (stairs_end(flight, top, 0.0) - end)) >= 0.0:
					return end
	return Vector2.INF


func level_at(height: float) -> int:
	return clampi(roundi(height / FLOOR_HEIGHT), 0, levels.size() - 1)


## The upper floors and the stairs as solid shapes, for dead bodies to land on.
## The living need none, as they stand at height_at().
func solid_floors() -> Array[Shape3D]:
	if not _solid.is_empty():
		return _solid
	for level in range(1, levels.size()):
		for room: Dictionary in levels[level].rooms:
			if room.type == "stairs":
				continue
			for part: PackedVector2Array in room.parts:
				for piece in Geometry2D.decompose_polygon_in_convex(part):
					_solid.append(_slab(piece, func(_spot: Vector2) -> float: return level * FLOOR_HEIGHT))
	for flight in stairs:
		# A ramp through the middle of the steps, filled in below like the drawn
		# steps, or bodies that roll off its side end up under the stairs.
		var outline := stairs_outline(flight)
		_solid.append(_slab(outline, func(spot: Vector2) -> float:
			return (flight.level + (spot - flight.foot_a).dot(flight.run) / flight.run.length_squared()) * FLOOR_HEIGHT, flight.level * FLOOR_HEIGHT))
	return _solid


## A floor with its top at `height`, 0.3 m thick, or reaching down to `foot`.
static func _slab(outline: PackedVector2Array, height: Callable, foot := INF) -> ConvexPolygonShape3D:
	var points := PackedVector3Array()
	for corner in outline:
		var top: float = height.call(corner)
		points.append(Vector3(corner.x, top, corner.y))
		points.append(Vector3(corner.x, minf(top, foot) - 0.3, corner.y))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return shape


## The four corners of a flight, seen from above.
static func stairs_outline(flight: Dictionary) -> PackedVector2Array:
	return PackedVector2Array([flight.foot_a, flight.foot_b, flight.foot_b + flight.run, flight.foot_a + flight.run])


## Where to stand just before a flight's bottom step (top false) or top step.
static func stairs_end(flight: Dictionary, top: bool, back := END_CLEAR) -> Vector2:
	var middle: Vector2 = (flight.foot_a + flight.foot_b) / 2.0
	var along: Vector2 = flight.run.normalized()
	return middle + flight.run + along * back if top else middle - along * back


# --- The steps ---

## Turns the outline so its walls line up with the axes, once for each way the
## front could face, and finds the main block and wings.
func _face_street(outline: PackedVector2Array, outer_walls: Array[Dictionary]) -> bool:
	# Walls vote for a direction, longer ones louder. Four times the angle makes
	# walls at right angles agree.
	var vote := Vector2.ZERO
	for i in outline.size():
		var along := outline[i] - outline[i - 1]
		vote += Vector2.from_angle(along.angle() * 4.0) * along.length()
	var turn := vote.angle() / 4.0
	var doors := outer_walls.filter(func(w: Dictionary) -> bool: return w.door)
	var facing := Vector2.UP.rotated(turn)
	if not doors.is_empty():
		var front: Dictionary = doors[0]
		for door: Dictionary in doors:
			if door.get("front", false):
				front = door
		facing = (front.b - front.a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon(front.door_at + facing * 0.5, outline):
			facing = -facing
	# The quarter turn that brings the front closest to straight up.
	var quarter := roundi(angle_difference(turn, facing.angle() + PI / 2.0) / (PI / 2.0))
	for side: int in [0, 1, -1]:
		# Measured from the house's own corner, since far from the origin
		# the numbers get coarse.
		var frame := Transform2D(-(turn + (quarter + side) * PI / 2.0), Vector2.ZERO).scaled(Vector2.ONE / WorldMap.SCALE).translated_local(-outline[0])
		var view := { "frame": frame, "outline": frame * outline, "doors": [] }
		for door: Dictionary in doors:
			view.doors.append({ "at": frame * (door.door_at as Vector2), "front": door.get("front", doors.size() == 1), "wing": -1 })
		if side == 0:
			view.block = _main_block(view.outline)
			var block: Rect2 = view.block
			if minf(block.size.x, block.size.y) < HouseRules.MIN_BLOCK.x or block.get_area() < HouseRules.MIN_BLOCK.y:
				return false
			_cut_wings(view)
		else:
			var from_first: Transform2D = frame * (_views[0].frame as Transform2D).affine_inverse()
			var corner: Vector2 = from_first * (_views[0].block.position as Vector2)
			view.block = Rect2(corner, Vector2.ZERO).expand(from_first * (_views[0].block.end as Vector2))
			view.wings = _views[0].wings.map(func(p: PackedVector2Array) -> PackedVector2Array: return from_first * p)
			view.bumps = _views[0].bumps.map(func(p: PackedVector2Array) -> PackedVector2Array: return from_first * p)
		for door: Dictionary in view.doors:
			for i in view.wings.size():
				if _outline_distance(door.at, view.wings[i]) < 0.1:
					door.wing = i
		_views.append(view)
	return true


## The biggest upright rectangle inside an outline. Its sides follow the
## outline's own corners, so real walls line up with the rooms.
static func _main_block(outline: PackedVector2Array) -> Rect2:
	var xs := _lines(outline, 0)
	var ys := _lines(outline, 1)
	var columns := xs.size() - 1
	var rows := ys.size() - 1
	var inside := []
	for row in rows:
		var line := PackedByteArray()
		for column in columns:
			var low := Vector2(xs[column], ys[row])
			var size := Vector2(xs[column + 1], ys[row + 1]) - low
			var hits := 0
			for sample: Vector2 in [Vector2(0.5, 0.5), Vector2(0.08, 0.08), Vector2(0.92, 0.08), Vector2(0.92, 0.92), Vector2(0.08, 0.92)]:
				hits += int(Geometry2D.is_point_in_polygon(low + size * sample, outline))
			line.append(int(hits == 5))
		inside.append(line)
	var best := Rect2()
	for top in rows:
		var open := PackedByteArray()
		open.resize(columns)
		open.fill(1)
		for bottom in range(top, rows):
			var start := -1
			for column in columns + 1:
				if column < columns:
					open[column] = open[column] & inside[bottom][column]
				if column < columns and open[column]:
					if start < 0:
						start = column
				elif start >= 0:
					var found := Rect2(xs[start], ys[top], xs[column] - xs[start], ys[bottom + 1] - ys[top])
					if found.get_area() > best.get_area():
						best = found
					start = -1
	return best


## Where the outline has corners along one axis, with near-equal ones merged.
static func _lines(outline: PackedVector2Array, axis: int) -> PackedFloat32Array:
	var all := []
	for point in outline:
		all.append(point[axis])
	all.sort()
	var lines := PackedFloat32Array()
	var group := []
	for value: float in all:
		if not group.is_empty() and value - group[0] > 0.55:
			lines.append(group.reduce(func(sum: float, v: float) -> float: return sum + v) / group.size())
			group = []
		group.append(value)
	lines.append(group.reduce(func(sum: float, v: float) -> float: return sum + v) / group.size())
	return lines


## Sorts what lies outside the main block into wings, which are rooms of their
## own, and bumps, which widen the rooms beside them.
func _cut_wings(view: Dictionary) -> void:
	var block: Rect2 = view.block
	var around := WorldMap._bounds_of(view.outline).grow(1.0)
	var wings: Array[PackedVector2Array] = []
	var bumps: Array[PackedVector2Array] = []
	# The eight areas around the block, sides and corners.
	var xs := [around.position.x, block.position.x, block.end.x, around.end.x]
	var ys := [around.position.y, block.position.y, block.end.y, around.end.y]
	for n in 9:
		if n == 4:
			continue # the block itself
		var low := Vector2(xs[n % 3], ys[n / 3])
		var area := Rect2(low, Vector2(xs[n % 3 + 1], ys[n / 3 + 1]) - low)
		for piece in Geometry2D.intersect_polygons(view.outline, WorldMap._rect_polygon(area)):
			var size := WorldMap._bounds_of(piece).size
			if WorldMap._area(piece) < 0.05:
				continue
			if minf(size.x, size.y) >= HouseRules.WING_SIDE and WorldMap._area(piece) >= HouseRules.WING_AREA:
				wings.append(piece)
			else:
				bumps.append(piece)
	# Wings that meet at a corner of the block are one room. So is a bump that
	# only touches a wing.
	var merged := true
	while merged:
		merged = false
		for i in wings.size():
			for j in range(i + 1, wings.size()):
				if not merged and _touching(wings[i], wings[j]) > 0.8:
					merged = _merge_into(wings, i, wings[j])
					if merged:
						wings.remove_at(j)
	var block_polygon := WorldMap._rect_polygon(block)
	for i in range(bumps.size() - 1, -1, -1):
		if _touching(bumps[i], block_polygon) < 0.4:
			for w in wings.size():
				if _touching(bumps[i], wings[w]) > 0.3 and _merge_into(wings, w, bumps[i]):
					break
			bumps.remove_at(i)
	view.wings = []
	for wing in wings:
		view.wings.append_array(_without_spikes(wing))
	view.bumps = bumps


## A slanted outline can leave a wing with long spikes too thin to walk in, and
## a doorway must not go there. Shrinking it and growing it back loses them.
static func _without_spikes(shape: PackedVector2Array) -> Array[PackedVector2Array]:
	var clean: Array[PackedVector2Array] = []
	for core in Geometry2D.offset_polygon(shape, -0.3, Geometry2D.JOIN_MITER):
		for grown in Geometry2D.offset_polygon(core, 0.301, Geometry2D.JOIN_MITER):
			for piece in Geometry2D.intersect_polygons(grown, shape):
				if WorldMap._area(piece) > HouseRules.WING_AREA / 2.0:
					clean.append(piece)
	return clean


static func _merge_into(list: Array[PackedVector2Array], at: int, other: PackedVector2Array) -> bool:
	var joined := Geometry2D.merge_polygons(list[at], other)
	if joined.size() == 1:
		list[at] = joined[0]
	return joined.size() == 1


## The length of edge two upright shapes share.
static func _touching(p: PackedVector2Array, q: PackedVector2Array) -> float:
	var total := 0.0
	for i in p.size():
		for j in q.size():
			var shared := _overlap(p[i - 1], p[i], q[j - 1], q[j])
			total += maxf(shared.y - shared.x, 0.0)
	return total


## The stretch of edge a-b that edge c-d lies along, as distances from a.
static func _overlap(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> Vector2:
	var length := a.distance_to(b)
	if length < TOUCH:
		return Vector2.ZERO
	var along := (b - a) / length
	if absf(along.cross(c - a)) > TOUCH or absf(along.cross(d - a)) > TOUCH:
		return Vector2.ZERO
	var p := along.dot(c - a)
	var q := along.dot(d - a)
	return Vector2(maxf(minf(p, q), 0.0), minf(maxf(p, q), length))


static func _outline_distance(spot: Vector2, outline: PackedVector2Array) -> float:
	return WorldMap._distance_to_outline(spot, outline)


# --- Sketching: cells are [room type, Rect2] in the view's real meters ---

## A ground floor: the hall, with stairs if there are floors above, and a zone
## of rooms on one or both sides of it. Without stairs the hall may be left out.
func _sketch_ground() -> Dictionary:
	var pick := _rng.randf()
	var facing := 0 if pick < 0.7 else 1 if pick < 0.85 else 2
	var view: Dictionary = _views[facing]
	var block: Rect2 = view.block
	var wide := block.size.x
	var hall := HouseRules.HALL_WIDTH if _rng.randf() < 0.5 else 0.0
	if _floors > 1:
		hall = HouseRules.HALL_WIDTH + HouseRules.STAIR_WIDTH
		if block.size.y < HouseRules.STAIR_LENGTH + HouseRules.LANDING * 2.0:
			return {}
	var narrowest: float = HouseRules.ROOMS.bedroom.side
	# Where the hall goes: at the front door, at either end, or anywhere.
	var left := _rng.randf_range(narrowest, maxf(wide - hall - narrowest, narrowest))
	var way := _rng.randi_range(0, 5)
	if way <= 2:
		for door: Dictionary in view.doors:
			if door.front and hall > 0.0:
				left = door.at.x - block.position.x - hall / 2.0
	elif way <= 4 and hall > 0.0:
		left = 0.0 if way == 3 else wide - hall
	# A side is either deep enough for rooms or not there at all.
	if left < narrowest:
		left = 0.0 if left < narrowest * 0.6 and hall > 0.0 else narrowest
	if wide - hall - left < narrowest:
		left = wide - hall if wide - hall - left < narrowest * 0.6 and hall > 0.0 else wide - hall - narrowest
	if left < -0.01 or (left > 0.01 and left < narrowest - 0.01) or wide - hall < narrowest:
		return {}
	var spine := Rect2(block.position.x + left, block.position.y, hall, block.size.y)
	var drawn := { "view": facing, "spine": spine, "cells": [], "program": "ground" if _floors > 1 else "only", "level": 0, "score": 0.0 if facing == 0 else 12.0 }
	if _floors > 1:
		# The stairs go against a wall of the hall: the outer one if there is one.
		var stair_left := left < 0.01 or (wide - hall - left > 0.01 and _rng.randf() < 0.5)
		var slack := block.size.y - HouseRules.STAIR_LENGTH - HouseRules.LANDING * 2.0
		var start := HouseRules.LANDING + (slack * _rng.randf() if _rng.randf() < 0.3 else minf(slack, 0.4))
		drawn.stairs = Rect2(spine.position + Vector2(0.0 if stair_left else HouseRules.HALL_WIDTH, start), Vector2(HouseRules.STAIR_WIDTH, HouseRules.STAIR_LENGTH))
	_fill(drawn, block)
	return drawn


func _sketch_upper(ground: Dictionary) -> Dictionary:
	var drawn := { "view": ground.view, "spine": ground.spine, "stairs": ground.stairs, "cells": [], "program": "upper", "level": 1, "score": 0.0 }
	drawn.below = ground.cells
	_fill(drawn, _views[ground.view].block)
	return drawn


## Shares the floor's rooms out over the zones beside the hall and draws them.
func _fill(drawn: Dictionary, block: Rect2) -> void:
	var spine: Rect2 = drawn.spine
	var cells: Array = drawn.cells
	var hall_end := block.end.y
	var types: Array[String] = []
	var needed := 0
	for entry: Array in HouseRules.PROGRAMS[drawn.program]:
		if block.get_area() >= entry[1]:
			types.append(entry[0])
			needed += int(entry[1] == 0)
	drawn.needed = types.slice(0, needed)
	if spine.size.x > 0.0:
		# The back end of a long hall makes a good bathroom or closet.
		var used: float = drawn.stairs.end.y + HouseRules.LANDING if drawn.has("stairs") else block.position.y + block.size.y * 0.55
		var spare := block.end.y - used
		if spare >= 1.7 and spine.size.x >= 1.7 and _rng.randf() < 0.6:
			var depth := clampf(spare, 1.7, 3.0)
			for small: String in ["bath", "laundry", "closet"]:
				if types.has(small):
					types.erase(small)
					hall_end -= depth
					cells.append([small, Rect2(spine.position.x, hall_end, spine.size.x, depth)])
					break
		var hall := Rect2(spine.position, Vector2(spine.size.x, hall_end - spine.position.y))
		if drawn.has("stairs"):
			var flight: Rect2 = drawn.stairs
			cells.append(["stairs", flight])
			cells.append(["hall", Rect2(hall.position, Vector2(hall.size.x, flight.position.y - hall.position.y))])
			cells.append(["hall", Rect2(hall.position.x, flight.end.y, hall.size.x, hall.end.y - flight.end.y)])
			var beside := hall.position.x if flight.position.x > hall.position.x + 0.1 else flight.end.x
			cells.append(["hall", Rect2(beside, flight.position.y, hall.size.x - flight.size.x, flight.size.y)])
		else:
			cells.append(["hall", hall])
	var zones: Array[Rect2] = []
	for zone: Rect2 in [Rect2(block.position, Vector2(spine.position.x - block.position.x, block.size.y)),
			Rect2(spine.end.x, block.position.y, block.end.x - spine.end.x, block.size.y)]:
		if zone.size.x > 0.5:
			zones.append(zone)
	var shares: Array = [[], []]
	var load_of := [0.0, 0.0]
	var split: bool = drawn.program == "only" and zones.size() == 2
	var public_side := _rng.randi_range(0, 1)
	types.sort_custom(func(a: String, b: String) -> bool: return HouseRules.ROOMS[a].area[1] > HouseRules.ROOMS[b].area[1])
	for type in types:
		var side := 0
		if split:
			side = public_side if HouseRules.PUBLIC.has(type) else 1 - public_side
		elif zones.size() == 2:
			var room_left := func(i: int) -> float: return zones[i].get_area() - load_of[i] + _rng.randf_range(-6.0, 6.0)
			side = 0 if room_left.call(0) > room_left.call(1) else 1
		shares[side].append(type)
		load_of[side] += HouseRules.ROOMS[type].area[1]
	for i in zones.size():
		var hall_on_right := spine.position.x > zones[i].position.x
		var homely: bool = drawn.program == "upper" or (split and i != public_side)
		_fill_zone(drawn, zones[i], shares[i], hall_on_right, homely)


## Draws one zone: rooms in a row from front to back, or a hall down the middle
## with a row on each side when it is a wide one full of bedrooms.
func _fill_zone(drawn: Dictionary, zone: Rect2, types: Array, hall_on_right: bool, homely: bool) -> void:
	var deep_enough: bool = zone.size.y >= HouseRules.ROOMS.bedroom.side * 2.0 + HouseRules.HALL_WIDTH
	var placed := { "flip": hall_on_right, "along_x": false }
	if homely and deep_enough and zone.size.x >= HouseRules.BRANCH_HALL_FROM and types.size() >= 3 and _rng.randf() < 0.85:
		var spare := zone.size.y - HouseRules.HALL_WIDTH
		var front := clampf(spare * _rng.randf_range(0.35, 0.65), HouseRules.ROOMS.bedroom.side, spare - HouseRules.ROOMS.bedroom.side)
		if drawn.has("stairs"):
			# It has to start clear of the stairs, at one of the landings.
			var flight: Rect2 = drawn.stairs
			var on_this_side: bool = (flight.position.x > drawn.spine.position.x + 0.1) != hall_on_right
			var hall_top := zone.position.y + front
			if on_this_side and hall_top < flight.end.y and hall_top + HouseRules.HALL_WIDTH > flight.position.y:
				front = flight.end.y - zone.position.y
				if front > spare - HouseRules.ROOMS.bedroom.side:
					drawn.score += 40.0
					front = spare - HouseRules.ROOMS.bedroom.side
		drawn.cells.append(["hall", Rect2(zone.position + Vector2(0, front), Vector2(zone.size.x, HouseRules.HALL_WIDTH))])
		var rows: Array[Rect2] = [Rect2(zone.position, Vector2(zone.size.x, front)),
				Rect2(zone.position + Vector2(0, front + HouseRules.HALL_WIDTH), Vector2(zone.size.x, spare - front))]
		var shares := [[], []]
		var room_left := [rows[0].get_area(), rows[1].get_area()]
		for type: String in types:
			var row := 0 if room_left[0] + _rng.randf_range(-5.0, 5.0) > room_left[1] else 1
			shares[row].append(type)
			room_left[row] -= HouseRules.ROOMS[type].area[1]
		for row in 2:
			# The hall runs along the row's long side here, so every room meets it.
			_fill_row(drawn, rows[row], shares[row], { "flip": row == 0, "along_x": true })
		return
	_fill_row(drawn, zone, types, placed)


## Cuts a zone across into bands, and wide bands into rooms side by side.
## "along_x" runs the bands from left to right instead of front to back, and
## "flip" says the hall is at the far side of each band rather than the near one.
func _fill_row(drawn: Dictionary, zone: Rect2, types: Array, placed: Dictionary) -> void:
	var along: int = 0 if placed.along_x else 1
	var length := zone.size[along]
	var width := zone.size[1 - along]
	var filler: Array = HouseRules.FILLERS[drawn.program].duplicate()
	var list := types.duplicate()
	var wanted := func() -> float: return list.reduce(func(sum: float, t: String) -> float: return sum + HouseRules.ROOMS[t].area[1], 0.0)
	while not filler.is_empty() and wanted.call() * 1.3 < zone.get_area():
		var extra: String = filler.pop_front()
		if HouseRules.ROOMS[extra].area[1] < zone.get_area() - wanted.call() * 0.85:
			list.append(extra)
	if list.is_empty():
		list.append(HouseRules.FILLERS[drawn.program][0])
	# Front to back by where each room likes to be, with a little chance.
	var order := {}
	for i in list.size():
		order[i] = HouseRules.ROOMS[list[i]].place + _rng.randf_range(-0.25, 0.25)
	var indices := order.keys()
	indices.sort_custom(func(a: int, b: int) -> bool: return order[a] < order[b])
	var bands: Array = []
	var shortest := PackedFloat32Array()
	var target := PackedFloat32Array()
	while true:
		bands = _make_bands(indices.map(func(i: int) -> String: return list[i]), width)
		shortest = PackedFloat32Array()
		target = PackedFloat32Array()
		var least := 0.0
		for band: Array in bands:
			var side := 0.0
			var area := 0.0
			for type: String in band:
				side = maxf(side, HouseRules.ROOMS[type].side)
				area += HouseRules.ROOMS[type].area[1]
			shortest.append(side)
			target.append(area / width)
			least += side
		if least <= length + 0.01 or indices.size() == 1:
			break
		# Too many rooms. The one with the least need to be here goes.
		var least_needed := 0
		for n in indices.size():
			if not drawn.needed.has(list[indices[n]]) and (drawn.needed.has(list[indices[least_needed]]) \
					or HouseRules.ROOMS[list[indices[n]]].area[1] <= HouseRules.ROOMS[list[indices[least_needed]]].area[1]):
				least_needed = n
		indices.remove_at(least_needed)
	# Share the length out, keeping every band's shortest.
	var low := 0.0
	var high := 20.0
	for i in 14:
		var scale := (low + high) / 2.0
		var total := 0.0
		for b in bands.size():
			total += maxf(shortest[b], target[b] * scale)
		if total > length:
			high = scale
		else:
			low = scale
	var at := zone.position[along]
	for b in bands.size():
		var size := maxf(shortest[b], target[b] * low)
		if b == bands.size() - 1:
			size = zone.end[along] - at
		var band: Array = bands[b]
		var total := 0.0
		for type: String in band:
			total += HouseRules.ROOMS[type].area[1]
		var across := zone.position[1 - along]
		var room_for := width
		for n in band.size():
			var type: String = band[band.size() - 1 - n] if placed.flip else band[n]
			var part: float = width * HouseRules.ROOMS[type].area[1] / total
			if band.size() == 2:
				var other: String = band[n] if placed.flip else band[1 - n]
				part = clampf(part, HouseRules.ROOMS[type].side, maxf(width - HouseRules.ROOMS[other].side, HouseRules.ROOMS[type].side))
			if n == band.size() - 1:
				part = room_for
			room_for -= part
			var rect := Rect2(at, across, size, part) if along == 0 else Rect2(across, at, part, size)
			drawn.cells.append([type, rect])
			across += part
		at += size


## Groups rooms that would be too thin on their own into bands of two, the first
## nearest the hall.
func _make_bands(types: Array, width: float) -> Array:
	var bands := []
	var i := 0
	while i < types.size():
		var type: String = types[i]
		var room: Dictionary = HouseRules.ROOMS[type]
		var next: String = types[i + 1] if i + 1 < types.size() else ""
		if not next.is_empty() and width >= room.side + HouseRules.ROOMS[next].side:
			var thin: bool = room.area[1] / width < room.side
			var both_small: bool = room.has("small") and HouseRules.ROOMS[next].has("small")
			var next_thin: bool = HouseRules.ROOMS[next].area[1] / width < HouseRules.ROOMS[next].side
			if both_small or (thin and next_thin) or (width > 6.5 and _rng.randf() < 0.6):
				# A closet or ensuite can be reached from a bedroom, so it goes far from the hall.
				bands.append([next, type] if ["ensuite", "closet"].has(type) else [type, next])
				i += 2
				continue
		bands.append([type])
		i += 1
	return bands


# --- Judging ---

## Adds up how far a sketch is from the rules. Stops early once it is worse than `limit`.
func _judge(drawn: Dictionary, limit: float) -> void:
	var view: Dictionary = _views[drawn.view]
	var block: Rect2 = view.block
	var cells: Array = drawn.cells
	var total: float = drawn.score
	var types := cells.map(func(cell: Array) -> String: return cell[0])
	for need: String in drawn.needed:
		if not types.has(need):
			total += 100.0
	for cell: Array in cells:
		if cell[0] == "hall" or cell[0] == "stairs":
			continue
		var room: Dictionary = HouseRules.ROOMS[cell[0]]
		var rect: Rect2 = cell[1]
		var area := rect.get_area()
		var short := minf(rect.size.x, rect.size.y)
		total += 40.0 * maxf(room.area[0] / area - 1.0, 0.0) + 25.0 * maxf(area / room.area[2] - 1.0, 0.0)
		total += 40.0 * maxf(room.side - short, 0.0)
		total += 12.0 * maxf(maxf(rect.size.x, rect.size.y) / short - 2.0, 0.0)
		# Rooms people live in want an outside wall, for windows.
		if not room.has("small") and rect.position.x > block.position.x + 0.1 and rect.end.x < block.end.x - 0.1 \
				and rect.position.y > block.position.y + 0.1 and rect.end.y < block.end.y - 0.1:
			total += 20.0
		if drawn.view == 0:
			var place := (rect.get_center().y - block.position.y) / block.size.y
			total += 6.0 * absf(place - room.place) if room.place != 0.5 else 0.0
		# Pipes: a bathroom over another wet room.
		if drawn.has("below") and cell[0] in ["bath", "ensuite"]:
			if not drawn.below.any(func(c: Array) -> bool: return c[0] in ["bath", "kitchen", "laundry"] and c[1].intersects(rect)):
				total += 5.0
	if drawn.level == 0:
		for door: Dictionary in view.doors:
			if door.wing >= 0:
				continue
			var spot: Vector2 = door.at.clamp(block.position + Vector2(0.02, 0.02), block.end - Vector2(0.02, 0.02))
			for cell: Array in cells:
				if cell[1].has_point(spot):
					var wrong: float = 60.0 if cell[0] == "stairs" else HouseRules.OUTSIDE_DOOR.get(cell[0], HouseRules.WRONG_OUTSIDE_DOOR)
					total += wrong * (1.5 if door.front else 0.6)
					# A partition should not run into the doorway.
					var rect: Rect2 = cell[1]
					var on_side := absf(spot.x - block.position.x) < 0.1 or absf(spot.x - block.end.x) < 0.1
					var spare := minf(spot.y - rect.position.y, rect.end.y - spot.y) if on_side else minf(spot.x - rect.position.x, rect.end.x - spot.x)
					if spare < 0.65:
						total += 8.0
	if total < limit:
		# Which rooms could be reached, and how well.
		var shared := {}
		for i in cells.size():
			for j in range(i + 1, cells.size()):
				if cells[i][0] == "stairs" or cells[j][0] == "stairs":
					continue
				var length := _rects_touch(cells[i][1], cells[j][1])
				if length >= DOOR_ROOM:
					shared[Vector2i(i, j)] = length
		var links := _link(types, shared)
		total += links.wrong
	drawn.score = total


static func _rects_touch(p: Rect2, q: Rect2) -> float:
	var x := minf(p.end.x, q.end.x) - maxf(p.position.x, q.position.x)
	var y := minf(p.end.y, q.end.y) - maxf(p.position.y, q.position.y)
	if absf(x) < TOUCH:
		return y
	return x if absf(y) < TOUCH else 0.0


## Decides which rooms get a doorway between them. `shared` holds how much wall
## each pair shares. Every room is joined to the hall, directly or through a room
## it may be entered from. { "pairs": { Vector2i: is a wide opening }, "wrong":
## how badly the rules had to bend }
static func _link(types: Array, shared: Dictionary) -> Dictionary:
	var pairs := {}
	var wrong := 0.0
	var root := types.find("hall")
	if root < 0:
		root = maxi(types.find("living"), 0)
	var reached := { root: true }
	var near := {}
	for pair: Vector2i in shared:
		near.get_or_add(pair.x, []).append(pair.y)
		near.get_or_add(pair.y, []).append(pair.x)
	while true:
		var best := INF
		var from := -1
		var to := -1
		for room: int in reached:
			for other: int in near.get(room, []):
				if reached.has(other):
					continue
				var cost := 60.0
				if types[other] == types[room] and types[room] == "hall":
					cost = -1.0
				elif HouseRules.ROOMS.has(types[other]):
					var rank: int = HouseRules.ROOMS[types[other]].from.find(types[room])
					if rank >= 0:
						cost = rank
					elif HouseRules.DEAD_ENDS.has(types[room]):
						cost = 90.0
				if cost < best:
					best = cost
					from = room
					to = other
		if to < 0:
			break
		reached[to] = true
		wrong += best if best >= 60.0 else maxf(best, 0.0)
		pairs[Vector2i(mini(from, to), maxi(from, to))] = false
	for i in types.size():
		if types[i] != "stairs" and not reached.has(i):
			wrong += 120.0
	for pair: Vector2i in shared:
		for open: Array in HouseRules.OPEN_BETWEEN:
			if open.has(types[pair.x]) and open.has(types[pair.y]) and types[pair.x] != types[pair.y]:
				pairs[pair] = true
	return { "pairs": pairs, "wrong": wrong }


# --- From sketch to walls ---

## Fits the best sketch to the real outline and adds the floor to the plan.
func _finish(drawn: Dictionary, view: Dictionary, level: int, outer_walls: Array[Dictionary]) -> void:
	var block: Rect2 = view.block
	var rooms: Array[Dictionary] = []
	var hall := {}
	for cell: Array in drawn.cells:
		var parts: Array[PackedVector2Array] = []
		for piece in Geometry2D.intersect_polygons(WorldMap._rect_polygon(cell[1]), view.outline):
			parts.append(piece)
		if cell[0] == "stairs":
			parts = [WorldMap._rect_polygon(cell[1])]
		else:
			parts.append_array(_bumps_beside(cell[1], block, view.bumps))
		if parts.is_empty():
			continue
		if cell[0] == "hall" and not hall.is_empty():
			hall.parts.append_array(parts)
			continue
		var room := { "type": cell[0], "parts": parts }
		if cell[0] == "hall":
			hall = room
		rooms.append(room)
	if level == 0:
		_add_wings(rooms, view)
	_split_halls(rooms)
	var edges := _shared_edges(rooms)
	var to_world: Transform2D = (view.frame as Transform2D).affine_inverse()
	var walls: Array[Dictionary] = []
	var add_wall := func(a: Vector2, b: Vector2) -> Dictionary:
		var wall := { "a": to_world * a, "b": to_world * b, "door": false, "level": level }
		walls.append(wall)
		return wall
	# Doorways go in the longest stretch of wall each pair shares.
	var shared := {}
	var longest := {}
	for n in edges.between.size():
		var edge: Dictionary = edges.between[n]
		if rooms[edge.pair.x].type == "stairs" or rooms[edge.pair.y].type == "stairs":
			continue
		var length: float = edge.a.distance_to(edge.b)
		if length >= DOOR_ROOM and length > shared.get(edge.pair, 0.0):
			shared[edge.pair] = length
			longest[edge.pair] = n
	var links := _link(rooms.map(func(r: Dictionary) -> String: return r.type), shared)
	for n in edges.between.size():
		var edge: Dictionary = edges.between[n]
		var one: String = rooms[edge.pair.x].type
		var two: String = rooms[edge.pair.y].type
		if (one == "stairs" and two == "hall") or (one == "hall" and two == "stairs"):
			continue # open, or railed off with the stairs
		var wall: Dictionary = add_wall.call(edge.a, edge.b)
		if links.pairs.has(edge.pair) and longest.get(edge.pair, -1) == n:
			var length: float = wall.a.distance_to(wall.b)
			wall.door = true
			wall.door_width = WorldMap.DOOR_WIDTH
			if links.pairs[edge.pair]:
				wall.door_width = clampf(length - 0.8, WorldMap.DOOR_WIDTH, HouseRules.OPENING_WIDTH * WorldMap.SCALE)
			var spare: float = maxf(length - wall.door_width - 0.6, 0.0) / 2.0
			wall.door_at = (wall.a + wall.b) / 2.0 + (wall.b - wall.a) / length * spare * _rng.randf_range(-0.7, 0.7)
	if level > 0:
		for edge: Dictionary in edges.outer:
			add_wall.call(edge.a, edge.b)
	else:
		# Where the outline bulges out beside the stairs, a wall closes the gap.
		for edge: Dictionary in edges.outer:
			if rooms[edge.room].type == "stairs" and _outline_distance((edge.a + edge.b) / 2.0, view.outline) > 0.06:
				add_wall.call(edge.a, edge.b)
		_clear_outside_doors(walls, outer_walls)
	for room in rooms:
		room.area = 0.0
		for i in room.parts.size():
			room.area += WorldMap._area(room.parts[i])
			room.parts[i] = to_world * room.parts[i]
	if drawn.has("stairs") and level < _floors - 1:
		var flight: Rect2 = drawn.stairs
		var on_left: bool = flight.position.x < drawn.spine.position.x + 0.1
		var open_x := flight.end.x if on_left else flight.position.x
		stairs.append({ "level": level, "foot_a": to_world * flight.position, "foot_b": to_world * Vector2(flight.end.x, flight.position.y),
				"run": to_world.basis_xform(Vector2(0, flight.size.y)),
				"rail_a": to_world * Vector2(open_x, flight.position.y), "rail_b": to_world * Vector2(open_x, flight.end.y) })
	levels.append({ "rooms": rooms, "walls": walls, "bent": links.wrong })


## The parts of the outline's bumps straight out from a cell.
static func _bumps_beside(cell: Rect2, block: Rect2, bumps: Array) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	const FAR := 50.0
	for side in 4:
		var axis := side % 2
		var low := side < 2
		if absf((cell.position if low else cell.end)[axis] - (block.position if low else block.end)[axis]) > TOUCH:
			continue
		var reach := cell
		reach.position[axis] = block.position[axis] - FAR if low else block.end[axis]
		reach.size[axis] = FAR
		for bump: PackedVector2Array in bumps:
			for piece in Geometry2D.intersect_polygons(bump, WorldMap._rect_polygon(reach)):
				# Not slivers that only touch it with their thin end, nor ones
				# so flat that both their sides would pass for the same wall.
				var contact := _touching(piece, WorldMap._rect_polygon(cell))
				if contact > 0.4 and WorldMap._area(piece) / contact > TOUCH * 1.5:
					found.append(piece)
	return found


## Gives each wing a use, by its size and by what the house still lacks.
func _add_wings(rooms: Array[Dictionary], view: Dictionary) -> void:
	var house := WorldMap._area(view.outline)
	var has := func(type: String) -> bool: return rooms.any(func(r: Dictionary) -> bool: return r.type == type)
	for i in view.wings.size():
		var pieces: Array[PackedVector2Array] = [view.wings[i]]
		# Big wings are cut into rooms no bigger than a garage.
		var most: float = HouseRules.ROOMS.garage.area[2]
		while pieces.any(func(p: PackedVector2Array) -> bool: return WorldMap._area(p) > most) and pieces.size() < 12:
			var halves: Array[PackedVector2Array] = []
			for piece in pieces:
				if WorldMap._area(piece) <= most:
					halves.append(piece)
					continue
				var box := WorldMap._bounds_of(piece).grow(1.0)
				var axis := 0 if box.size.x > box.size.y else 1
				for half in 2:
					var side := box
					side.size[axis] = box.size[axis] / 2.0
					side.position[axis] += side.size[axis] * half
					halves.append_array(Geometry2D.intersect_polygons(piece, WorldMap._rect_polygon(side)))
			pieces = halves
		for piece in pieces:
			var area := WorldMap._area(piece)
			var box := WorldMap._bounds_of(piece).size
			var short := minf(box.x, box.y)
			var doors: Array = view.doors.filter(func(d: Dictionary) -> bool: return _outline_distance(d.at, piece) < 0.1)
			var choices := []
			if doors.any(func(d: Dictionary) -> bool: return d.front):
				choices = ["family", "sunroom"]
			else:
				if house >= HouseRules.GARAGE_HOUSE_AREA and not has.call("garage") and (not doors.is_empty() or _rng.randf() < 0.5):
					choices.append("garage")
				if not has.call("family"):
					choices.append("family")
				if not has.call("dining") and not has.call("sunroom"):
					choices.append("sunroom")
				if doors.is_empty():
					choices.append_array(["office", "laundry"])
				choices.append("sunroom")
			var chosen := "storage" if doors.is_empty() else "sunroom"
			for type: String in choices:
				var room: Dictionary = HouseRules.ROOMS[type]
				if area >= room.area[0] and area <= room.area[2] and short >= room.side:
					chosen = type
					break
			if chosen in ["storage", "sunroom"] and area > HouseRules.ROOMS.sunroom.area[2]:
				chosen = "family"
			rooms.append({ "type": chosen, "parts": [piece] as Array[PackedVector2Array] })


## The hall is one room, unless its parts do not touch.
static func _split_halls(rooms: Array[Dictionary]) -> void:
	for room: Dictionary in rooms.duplicate():
		if room.type != "hall" or room.parts.size() < 2:
			continue
		var left: Array = room.parts.duplicate()
		var first := true
		while not left.is_empty():
			var group: Array[PackedVector2Array] = [left.pop_front()]
			var grew := true
			while grew:
				grew = false
				for part: PackedVector2Array in left.duplicate():
					if group.any(func(p: PackedVector2Array) -> bool: return _touching(p, part) > 0.5):
						group.append(part)
						left.erase(part)
						grew = true
			if first:
				room.parts = group
				first = false
			else:
				rooms.append({ "type": "hall", "parts": group })


## Every stretch of edge two rooms share, as "between": [{ "pair", "a", "b" }],
## and every stretch no other part shares, as "outer": [{ "room", "a", "b" }].
static func _shared_edges(rooms: Array[Dictionary]) -> Dictionary:
	var edges := []
	for r in rooms.size():
		for part: PackedVector2Array in rooms[r].parts:
			for i in part.size():
				var a := part[i - 1]
				var b := part[i]
				if a.distance_to(b) < TOUCH:
					continue
				# Rooms only meet along upright lines, so sort edges by the line they are on.
				var axis := 0 if absf(a.x - b.x) < TOUCH else 1 if absf(a.y - b.y) < TOUCH else 2
				edges.append({ "room": r, "a": a, "b": b, "axis": axis, "line": a[axis] if axis < 2 else 0.0, "taken": [] })
	edges.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.axis < q.axis or (p.axis == q.axis and p.line < q.line))
	var stretches := {}
	for i in edges.size():
		var edge: Dictionary = edges[i]
		if edge.axis == 2:
			continue
		for j in range(i + 1, edges.size()):
			var other: Dictionary = edges[j]
			if other.axis != edge.axis or other.line - edge.line > TOUCH:
				break
			if (edge.b - edge.a).dot(other.b - other.a) > 0.0:
				continue # both on the same side of the line
			var overlap := _overlap(edge.a, edge.b, other.a, other.b)
			if overlap.y - overlap.x < TOUCH:
				continue
			edge.taken.append(overlap)
			other.taken.append(_overlap(other.a, other.b, edge.a, edge.b))
			if edge.room == other.room:
				continue
			var run := 1 - int(edge.axis)
			var along: Vector2 = (edge.b - edge.a).normalized()
			var p: Vector2 = edge.a + along * overlap.x
			var q: Vector2 = edge.a + along * overlap.y
			var pair := Vector2i(mini(edge.room, other.room), maxi(edge.room, other.room))
			var key := [pair, edge.axis, snappedf(edge.line, 0.1)]
			stretches.get_or_add(key, []).append([minf(p[run], q[run]), maxf(p[run], q[run]), edge.line])
	var between: Array[Dictionary] = []
	for key: Array in stretches:
		# Stretches that carry on from each other are one wall.
		var list: Array = stretches[key]
		list.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var joined := [list[0]]
		for next: Array in list.slice(1):
			if next[0] - joined[-1][1] < 0.1:
				joined[-1][1] = maxf(joined[-1][1], next[1])
			else:
				joined.append(next)
		for stretch: Array in joined:
			var a := Vector2(stretch[2], stretch[0]) if key[1] == 0 else Vector2(stretch[0], stretch[2])
			var b := Vector2(stretch[2], stretch[1]) if key[1] == 0 else Vector2(stretch[1], stretch[2])
			between.append({ "pair": key[0], "a": a, "b": b })
	var outer: Array[Dictionary] = []
	for edge: Dictionary in edges:
		var length: float = edge.a.distance_to(edge.b)
		var along: Vector2 = (edge.b - edge.a) / length
		edge.taken.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
		var at := 0.0
		for taken: Vector2 in edge.taken + [Vector2(length, length)]:
			if taken.x - at > TOUCH * 2.0:
				outer.append({ "room": edge.room, "a": edge.a + along * at, "b": edge.a + along * taken.x })
			at = maxf(at, taken.y)
	return { "between": between, "outer": outer }


## Slides an outside door along its wall when an inner wall runs into it.
static func _clear_outside_doors(walls: Array[Dictionary], outer_walls: Array[Dictionary]) -> void:
	for outer in outer_walls:
		if not outer.door:
			continue
		var along: Vector2 = (outer.b - outer.a).normalized()
		var length: float = outer.a.distance_to(outer.b)
		var half: float = outer.door_width / 2.0
		# Where along the outer wall the inner ones meet it.
		var blocks := [0.0, length]
		for wall in walls:
			for end: Vector2 in [wall.a, wall.b]:
				var at: float = (end - outer.a).dot(along)
				if absf((end - outer.a).cross(along)) < 0.4 and at > 0.0 and at < length:
					blocks.append(at)
		blocks.sort()
		var here: float = (outer.door_at - outer.a).dot(along)
		var best := INF
		var moved := here
		for i in range(1, blocks.size()):
			var low: float = blocks[i - 1] + half + 0.25
			var high: float = blocks[i] - half - 0.25
			if low <= high and absf(clampf(here, low, high) - here) < best:
				best = absf(clampf(here, low, high) - here)
				moved = clampf(here, low, high)
		outer.door_at = outer.a + along * moved
