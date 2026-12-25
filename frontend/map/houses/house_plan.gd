class_name HousePlan
extends RefCounted
## The inside of one building: its rooms, inner walls, doorways and stairs, on
## every floor. The rules are in HouseRules. The same outline, doors and seed
## always give the same plan.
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
## A house with a garage in it (see GarageMaker) is divided without that part, and the
## garage is then joined to the rooms beside it.
## A new way to lay out rooms only has to produce cells (step 2); the rest follows.
## Shops, offices and schools are sketched their own way (see "Other buildings"
## below), with halls between rows of rooms, or a shop floor in front. Blocks of
## flats are sketched by FlatPlan.

## World units. The next floor's walkway is this far above the last.
const FLOOR_HEIGHT := 4.0
## Rooms sharing less wall than this (real meters) cannot have a doorway.
const DOOR_ROOM := 1.15
const TOUCH := 0.03
## How far off a flight people walk before turning, to clear its railing. World units.
const END_CLEAR := 1.0

## One entry per floor, ground first, for the lowest HouseRules.OWN_FLOORS of them. The
## floors above are all like the last one here: read any floor with on_floor(), and how many
## there are from `floors`.
## "rooms": [{ "type", "parts": Array[PackedVector2Array], "area" (real m2) }]
## "walls": inner walls, plus the outer ones on upper floors, like
##   WorldMap.walls_of() with "level" added, and "outer" on the outer ones
var levels: Array[Dictionary] = []
## How many floors the building has inside, once the plan is done.
var floors: int:
	get:
		return _floors
## The outline of the floors above the ground: the building's own, without its
## wings, so their walls stand exactly on the ones below. Empty with one floor.
var upper_outline := PackedVector2Array()
## The windows on each floor, ground first: { "a", "b": their ends on the outside
## wall's line, "kind": "sash", "wide" or "small" }. Filled in here only for flats;
## a house's follow from its rooms (see Windows).
var windows: Array[Array] = []
## Each flight, from the ground up: { "level": the floor it starts on, "foot_a", "foot_b": the ends
## of its bottom edge, "run": Vector2 from the bottom edge to the top edge,
## "rail_a", "rail_b": its open side }
var stairs: Array[Dictionary] = []
## How far the building is turned from the axes. Its walls run this way.
var turn := 0.0
## How far the layout is from the rules. 0 is perfect.
var score := 0.0

## Floor -> the shapes around it, see solid_floors().
var _solid := {}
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
## A floor being turned from a sketch into rooms and walls, a step at a time.
var _half_done := {}
var _ground := {}
var _failed := false
## How many of each kind of room the finished floors of a house have.
var _had := {}
## One of HouseRules.KINDS, or "house".
var _kind := "house"
## The size of the stairs and the space at their ends. Small houses that have no
## room for the usual ones get steeper ones.
var _flight_length := HouseRules.STAIR_LENGTH
var _landing := HouseRules.LANDING
## The whole building's ground area, in real square meters.
var _footprint := 0.0
## How many homes the flats have so far.
var _homes := 0
## What FlatPlan draws from, and whether it still might.
var _seed := 0
var _as_flats := false
## A small block of flats: one home on each floor, laid out like a one-floor house.
var _stacked := false
## The garage that is one of its rooms, as GarageMaker makes them, or empty.
var _garage := {}


## Starts a plan. Call work() until it returns true, then check failed().
func _init(outline: PackedVector2Array, outer_walls: Array[Dictionary], wanted_floors: int, seed_value: int, kind := "house", garage := {}) -> void:
	_rng.seed = seed_value
	_seed = seed_value
	_kind = kind
	_as_flats = kind == "flats"
	_floors = clampi(wanted_floors, 1, HouseRules.MOST_FLOORS)
	_outline = outline
	_footprint = WorldMap._area(outline) / (WorldMap.SCALE * WorldMap.SCALE)
	if _as_flats and _footprint < FlatRules.ONE_HOME_BELOW:
		_stacked = true
		_as_flats = false
		_kind = "house"
	_outer_walls = outer_walls
	if kind == "house" and garage.get("attached", false):
		_garage = garage
		_outline = garage.rest


## A building that is one open room of a kind, such as a garage that stands apart, as a plan
## for Furniture to go by.
static func open_room(outline: PackedVector2Array, type: String) -> HousePlan:
	var none: Array[Dictionary] = []
	var plan := HousePlan.new(outline, none, 1, 0)
	var longest := 0.0
	for i in outline.size():
		var edge := outline[i] - outline[i - 1]
		if edge.length() > longest:
			longest = edge.length()
			plan.turn = fposmod(edge.angle(), PI / 2.0)
	plan.levels.append({ "rooms": [{ "type": type, "parts": [outline] as Array[PackedVector2Array], "area": plan._footprint }], "walls": none })
	return plan


## Does the next bit of planning, a millisecond or so. True when all done.
func work() -> bool:
	if _failed or levels.size() == _own_floors():
		return true
	if not _half_done.is_empty():
		if not _half_done.has("edges"):
			_half_done.edges = _shared_edges(_half_done.rooms)
			return false
		_add_level(_half_done)
		_half_done = {}
		return levels.size() == _own_floors()
	if _views.is_empty():
		_failed = not _face_street(_outline, _outer_walls)
		return _failed
	if _as_flats and _best.is_empty():
		# Nothing is left to chance once the building is known, so one try is enough.
		_best = FlatPlan.floor_above(_ground) if _level > 0 else FlatPlan.sketch(_views, _floors, _flight_length, _landing, _seed)
		if _best.is_empty() and (_floors == 1 or _landing == HouseRules.TIGHT_LANDING):
			# Too small or odd for that. HousePlan's own way asks for less.
			_as_flats = false
			_landing = HouseRules.LANDING
			_flight_length = HouseRules.STAIR_LENGTH
			return false
	elif _stacked and _level > 0 and _best.is_empty():
		_best = _ground.merged({ "level": 1 }, true)
	var most: int = 0 if _as_flats or (_stacked and _level > 0) else HouseRules.TRIES if _kind == "house" else HouseRules.OTHER_TRIES
	if _tries < most and not (_tries >= HouseRules.FEWEST_TRIES and _best.get("score", INF) < HouseRules.GOOD_ENOUGH):
		_tries += 1
		var drawn := {}
		if _kind == "house":
			drawn = _sketch_ground() if _level == 0 else _sketch_upper(_ground)
		else:
			drawn = _sketch_other() if _level == 0 else _sketch_other_upper(_ground)
		if not drawn.is_empty():
			_judge(drawn, _best.get("score", INF))
			if _best.is_empty() or drawn.score < _best.score:
				_best = drawn
		return false
	if _best.is_empty():
		if _floors == 1:
			_failed = true
			return true
		if _landing == HouseRules.LANDING:
			_landing = HouseRules.TIGHT_LANDING
			_flight_length = HouseRules.TIGHT_STAIR_LENGTH
		else:
			_floors = 1 # no room for stairs
		_tries = 0
		return false
	if _level == 0:
		_ground = _best
	score += _best.score
	_half_done = { "drawn": _best, "level": _level, "rooms": _fit_rooms(_best, _views[_best.view], _level) }
	for room: Dictionary in _half_done.rooms:
		_had[room.type] = _had.get(room.type, 0) + 1
	_level += 1
	_tries = 0
	_best = {}
	return false


func _own_floors() -> int:
	return mini(_floors, HouseRules.OWN_FLOORS)


## The rooms and inner walls of any floor, as `levels` has them.
func on_floor(level: int) -> Dictionary:
	return levels[mini(level, levels.size() - 1)]


## True when the outline is too small or too odd to divide.
func failed() -> bool:
	return _failed


## What will stand above the ground floor, told before a single room is drawn: { "levels":
## how many floors the plan will have, or 0 if it will fail, "above": what `upper_outline`
## will be, empty for one floor }. Drawing the rooms takes about forty times as long, and
## the far view asks this for every building in sight (see WorldMap.tops_from_afar()).
##
## Both follow from the plan's first step, which finds the block and the wings. Only
## flats can still turn out otherwise, where FlatPlan gives up on an odd outline.
func foresee() -> Dictionary:
	if _views.is_empty() and not _failed:
		work()
	var seen := { "levels": 0, "above": PackedVector2Array() }
	if _failed:
		return seen
	seen.levels = _floors
	if _floors > 1 and _kind == "house" and not _stairs_could_fit():
		seen.levels = 1
	if seen.levels > 1:
		# As _add_level() makes it. The wings are the same whichever view is drawn.
		var view: Dictionary = _views[0]
		seen.above = _outline_above(_outline, view.merged({ "wings": [] }, true) if _as_flats else view)
	return seen


## False when _sketch_ground() has nowhere to put stairs in the block: not the tight
## ones, and not with the block turned sideways.
func _stairs_could_fit() -> bool:
	var size: Vector2 = _views[0].block.size
	for way in 2:
		if size[1 - way] >= HouseRules.TIGHT_STAIR_LENGTH + HouseRules.TIGHT_LANDING * 2.0 \
				and size[way] - HouseRules.HALL_WIDTH - HouseRules.STAIR_WIDTH >= HouseRules.ROOMS.bedroom.side:
			return true
	return false


func room_at(spot: Vector2, level: int) -> Dictionary:
	if level < _floors:
		for room: Dictionary in on_floor(level).rooms:
			for part: PackedVector2Array in room.parts:
				if Geometry2D.is_point_in_polygon(spot, part):
					return room
	return {}


## The height a person at `point` stands at: a floor, or partway up the stairs.
func height_at(point: Vector3) -> float:
	var level := level_at(point.y)
	var best := level * FLOOR_HEIGHT
	var off := INF
	for flight in flights_at(level):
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
	for flight in flights_at(level_at(point.y)):
		var climbed := climb(flight, Vector2(point.x, point.z))
		if climbed >= 0.0 and absf((flight.level + climbed) * FLOOR_HEIGHT - point.y) < FLOOR_HEIGHT / 2.0:
			return flight
	return {}


## The flight between a floor and the next one up.
func flight_from(level: int) -> Dictionary:
	return stairs[level] if level >= 0 and level < stairs.size() else {}


## The flights that lead down and up from a floor. A tower has too many to go through all.
func flights_at(level: int) -> Array[Dictionary]:
	return stairs.slice(maxi(level - 1, 0), level + 1)


## Where someone just off the end of a flight should walk before turning, or
## INF for anywhere else.
func off_stairs(spot: Vector2, level: int) -> Vector2:
	for flight in flights_at(level):
		for top: bool in [false, true]:
			if flight.level + int(top) == level:
				var end := stairs_end(flight, top)
				if climb(flight, spot) < 0.0 and climb(flight, spot + (stairs_end(flight, top, 0.0) - end)) >= 0.0:
					return end
	return Vector2.INF


func level_at(height: float) -> int:
	return clampi(roundi(height / FLOOR_HEIGHT), 0, _floors - 1)


## The upper floors and the stairs as solid shapes, for dead bodies to land on.
## The living need none, as they stand at height_at(). Of a building with many floors, only
## those around the floor someone dies on.
func solid_floors(near := 0) -> Array[Shape3D]:
	var all := _floors <= HouseRules.OWN_FLOORS
	var key := 0 if all else near
	if _solid.has(key):
		return _solid[key]
	var made: Array[Shape3D] = []
	_solid[key] = made
	for level in range(1, _floors) if all else range(maxi(near - 1, 1), mini(near + 2, _floors)):
		for room: Dictionary in on_floor(level).rooms:
			if room.type == "stairs":
				continue
			for part: PackedVector2Array in room.parts:
				for piece in Geometry2D.decompose_polygon_in_convex(part):
					made.append(_slab(piece, func(_spot: Vector2) -> float: return level * FLOOR_HEIGHT))
	for flight in stairs if all else stairs.slice(maxi(near - 2, 0), near + 1):
		# A ramp through the middle of the steps, filled in below like the drawn
		# steps, or bodies that roll off its side end up under the stairs.
		var outline := stairs_outline(flight)
		made.append(_slab(outline, func(spot: Vector2) -> float:
			return (flight.level + (spot - flight.foot_a).dot(flight.run) / flight.run.length_squared()) * FLOOR_HEIGHT, flight.level * FLOOR_HEIGHT))
	return made


## A floor with its top at `height`, or reaching down to `foot`. It is thicker than the
## drawn one, or a body that falls into the stairwell can end up hanging in its edge.
static func _slab(outline: PackedVector2Array, height: Callable, foot := INF) -> ConvexPolygonShape3D:
	var points := PackedVector3Array()
	for corner in outline:
		var top: float = height.call(corner)
		points.append(Vector3(corner.x, top, corner.y))
		points.append(Vector3(corner.x, minf(top, foot) - 1.0, corner.y))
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
	turn = vote.angle() / 4.0
	if not _garage.is_empty():
		# The walls it was cut out along have to line up exactly.
		turn = _garage.out.angle() - roundf(_garage.out.angle() / (PI / 2.0)) * PI / 2.0
	var doors := outer_walls.filter(func(w: Dictionary) -> bool: return w.door and not w.has("garage"))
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
		if not _garage.is_empty():
			view.garage = frame * (_garage.shape as PackedVector2Array)
		for door: Dictionary in doors:
			view.doors.append({ "at": frame * (door.door_at as Vector2), "front": door.get("front", doors.size() == 1), "wing": -1 })
		if side == 0:
			view.block = _main_block(view.outline, WorldMap._bounds_of(view.garage) if view.has("garage") else Rect2())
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
## outline's own corners, so real walls line up with the rooms. `cut` is what was cut
## out of the outline: rooms have to meet its sides exactly, to get doors there.
static func _main_block(outline: PackedVector2Array, cut := Rect2()) -> Rect2:
	var xs := _lines(outline, 0, cut)
	var ys := _lines(outline, 1, cut)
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
static func _lines(outline: PackedVector2Array, axis: int, cut := Rect2()) -> PackedFloat32Array:
	var all := []
	for point in outline:
		all.append(point[axis])
	all.sort()
	# Outlines with very many corners are looked at more roughly, to save time.
	var close: float = maxf(0.55, (all[-1] - all[0]) / 30.0 if all.size() > 30 else 0.0)
	var middle := func(group: Array) -> float:
		for value: float in group:
			if cut.has_area() and minf(absf(value - cut.position[axis]), absf(value - cut.end[axis])) < 0.01:
				return value
		return group.reduce(func(sum: float, v: float) -> float: return sum + v) / group.size()
	var lines := PackedFloat32Array()
	var group := []
	for value: float in all:
		if not group.is_empty() and value - group[0] > close:
			lines.append(middle.call(group))
			group = []
		group.append(value)
	lines.append(middle.call(group))
	return lines


## Sorts what lies outside the main block into wings, which are rooms of their
## own, and bumps, which widen the rooms beside them.
func _cut_wings(view: Dictionary) -> void:
	_cut_wings_of(view)


static func _cut_wings_of(view: Dictionary) -> void:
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
		if block.size.y < _flight_length + _landing * 2.0:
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
	var drawn := { "view": facing, "spine": spine, "cells": [], "program": "ground" if _floors > 1 and not _stacked else "only", "level": 0, "score": 0.0 if facing == 0 else 12.0 }
	if _floors > 1:
		# The stairs go against a wall of the hall: the outer one if there is one.
		var stair_left := left < 0.01 or (wide - hall - left > 0.01 and _rng.randf() < 0.5)
		var slack := block.size.y - _flight_length - _landing * 2.0
		var start := _landing + (slack * _rng.randf() if _rng.randf() < 0.3 else minf(slack, HouseRules.FOYER_DEPTH.y - _landing))
		drawn.stairs = Rect2(spine.position + Vector2(0.0 if stair_left else HouseRules.HALL_WIDTH, start), Vector2(HouseRules.STAIR_WIDTH, _flight_length))
	_fill(drawn, block)
	return drawn


func _sketch_upper(ground: Dictionary) -> Dictionary:
	var drawn := { "view": ground.view, "spine": ground.spine, "stairs": ground.stairs, "cells": [], "program": "upper" if _level == 1 else "top", "level": 1, "score": 0.0 }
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
	drawn.have = _had.duplicate()
	for entry: Array in HouseRules.PROGRAMS[drawn.program]:
		if block.get_area() >= entry[1] and _may_have(drawn.have, entry[0]):
			types.append(entry[0])
			drawn.have[entry[0]] = drawn.have.get(entry[0], 0) + 1
			needed += int(entry[1] == 0)
	drawn.needed = types.slice(0, needed)
	if spine.size.x > 0.0:
		# The back end of a long hall makes a good bathroom or closet.
		var used: float = drawn.stairs.end.y + _landing if drawn.has("stairs") else block.position.y + block.size.y * 0.55
		var spare := block.end.y - used
		if spare >= 1.7 and spine.size.x >= 1.7 and _rng.randf() < 0.6:
			var depth := clampf(spare, 1.7, 3.0)
			for small: String in ["bath", "half_bath", "laundry", "closet"]:
				if types.has(small):
					types.erase(small)
					hall_end -= depth
					cells.append([small, Rect2(spine.position.x, hall_end, spine.size.x, depth)])
					break
		var hall := Rect2(spine.position, Vector2(spine.size.x, hall_end - spine.position.y))
		if drawn.has("stairs"):
			var flight: Rect2 = drawn.stairs
			cells.append(["stairs", flight])
			var front := Rect2(hall.position, Vector2(hall.size.x, flight.position.y - hall.position.y))
			cells.append(["foyer" if _enters(drawn, front) else "hall", front])
			cells.append(["hall", Rect2(hall.position.x, flight.end.y, hall.size.x, hall.end.y - flight.end.y)])
			var beside := hall.position.x if flight.position.x > hall.position.x + 0.1 else flight.end.x
			cells.append(["hall", Rect2(beside, flight.position.y, hall.size.x - flight.size.x, flight.size.y)])
		else:
			# The same in a house without stairs, if that leaves a hall behind it.
			var front := Rect2(hall.position, Vector2(hall.size.x, minf(HouseRules.FOYER_DEPTH.y, hall.size.y * 0.4)))
			if front.size.y >= HouseRules.FOYER_DEPTH.x and _enters(drawn, front):
				cells.append(["foyer", front])
				hall = Rect2(hall.position.x, front.end.y, hall.size.x, hall.end.y - front.end.y)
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


## Whether a house with these rooms may have one more of a kind.
static func _may_have(have: Dictionary, type: String) -> bool:
	return have.get(type, 0) < HouseRules.LIMITS.get(type, 1000)


## True when the front door opens into this part of the ground floor. Never in a
## small block of flats, where the hall is shared and the same on every floor.
func _enters(drawn: Dictionary, part: Rect2) -> bool:
	return drawn.level == 0 and not _stacked and _views[drawn.view].doors.any(func(door: Dictionary) -> bool:
		return door.front and door.wing < 0 and part.grow(0.3).has_point(door.at))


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
		if _may_have(drawn.have, extra) and HouseRules.ROOMS[extra].area[1] < zone.get_area() - wanted.call() * 0.85:
			list.append(extra)
			drawn.have[extra] = drawn.have.get(extra, 0) + 1
	if list.is_empty():
		var left: Array = HouseRules.FILLERS[drawn.program].filter(func(type: String) -> bool: return _may_have(drawn.have, type))
		list.append(left[0] if not left.is_empty() else "storage")
		drawn.have[list[0]] = drawn.have.get(list[0], 0) + 1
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
		drawn.have[list[indices[least_needed]]] -= 1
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


# --- Other buildings ---

## Flats, offices and schools: a hall from front to back with the stairs in it,
## and more halls off that, with rooms on both sides. Shops and the like have
## one big room in front and small ones behind it.
func _sketch_other() -> Dictionary:
	var rules: Dictionary = HouseRules.KINDS[_kind]
	var needed := _flight_length + _landing * 2.0 if _floors > 1 else 0.0
	# Turned sideways only when the stairs do not fit from front to back.
	var facing := 0 if _views[0].block.size.y >= needed else 1
	var view: Dictionary = _views[facing]
	var block: Rect2 = view.block
	if block.size.y < needed:
		return {}
	_homes = 0
	var drawn := { "view": facing, "cells": [], "program": "", "level": 0, "needed": [], "score": 0.0 }
	if rules.has("main"):
		return _sketch_shop(drawn, block, rules)
	drawn.spine = _place_spine(view)
	if drawn.spine.size.x <= 0.0:
		return {}
	if _floors > 1:
		_place_flight(drawn, block.position.y + _landing, block)
	_fill_halls(drawn, block, rules.rows)
	return drawn


func _sketch_other_upper(ground: Dictionary) -> Dictionary:
	var block: Rect2 = _views[ground.view].block
	var rules: Dictionary = HouseRules.KINDS[_kind]
	var rows: String = rules.get("rows", rules.get("upper", "offices"))
	if rows == "flats" and rules.has("main") and block.get_area() > HouseRules.FLATS_ABOVE_SHOP:
		rows = "offices"
	var spine: Rect2 = ground.spine
	spine.position.y = block.position.y
	spine.size.y = block.size.y
	_homes = 0
	var drawn := { "view": ground.view, "spine": spine, "stairs": ground.stairs, "cells": [], "program": "", "level": 1, "needed": [], "score": 0.0 }
	_fill_halls(drawn, block, rows)
	return drawn


## The hall from front to back: at the front door when it can be, and never so
## close to a side that the rooms there would be too narrow.
func _place_spine(view: Dictionary) -> Rect2:
	var block: Rect2 = view.block
	var wide := HouseRules.WIDE_HALL + (HouseRules.STAIR_WIDTH if _floors > 1 else 0.0)
	var least := HouseRules.ROW_DEPTH.x
	var room := block.size.x - wide
	if room < least:
		return Rect2()
	var left := room * _rng.randf_range(0.3, 0.7)
	for door: Dictionary in view.doors:
		if door.front and door.wing < 0 and _tries % 3 != 0:
			left = door.at.x - block.position.x - wide / 2.0
	if left < least:
		left = 0.0 if left < least / 2.0 or room < least * 2.0 else least
	if room - left < least:
		left = room if room - left < least / 2.0 or room < least * 2.0 else room - least
	return Rect2(block.position.x + left, block.position.y, wide, block.size.y)


## Puts the stairs along one side of the hall: an outside wall, or else the side
## with more space, whose rooms have halls of their own.
func _place_flight(drawn: Dictionary, top: float, block: Rect2) -> void:
	var spine: Rect2 = drawn.spine
	var left := spine.position.x - block.position.x
	var right := block.end.x - spine.end.x
	var on_left := left > right if minf(left, right) > 0.1 else left < right
	drawn.stairs = Rect2(spine.position.x if on_left else spine.end.x - HouseRules.STAIR_WIDTH, top, HouseRules.STAIR_WIDTH, _flight_length)


## The hall's own cells, around the stairs if it has them.
func _add_hall(drawn: Dictionary, hall: Rect2) -> void:
	if not drawn.has("stairs"):
		drawn.cells.append(["hall", hall])
		return
	var flight: Rect2 = drawn.stairs
	drawn.cells.append(["stairs", flight])
	drawn.cells.append(["hall", Rect2(hall.position, Vector2(hall.size.x, flight.position.y - hall.position.y))])
	drawn.cells.append(["hall", Rect2(hall.position.x, flight.end.y, hall.size.x, hall.end.y - flight.end.y)])
	var beside := hall.position.x if flight.position.x > hall.position.x + 0.1 else flight.end.x
	drawn.cells.append(["hall", Rect2(beside, flight.position.y, hall.size.x - flight.size.x, flight.size.y)])


## Fills a floor with the hall and rows of rooms along it. Wide sides get halls
## of their own, as many as it takes to keep the rooms from being too deep.
func _fill_halls(drawn: Dictionary, block: Rect2, rows: String) -> void:
	var spine: Rect2 = drawn.spine
	_add_hall(drawn, spine)
	var branches := _branches(drawn, block)
	for zone: Rect2 in [Rect2(block.position, Vector2(spine.position.x - block.position.x, block.size.y)),
			Rect2(spine.end.x, block.position.y, block.end.x - spine.end.x, block.size.y)]:
		if zone.size.x < 0.5:
			continue
		var on_left := zone.position.x < spine.position.x
		if zone.size.x <= HouseRules.ROW_DEPTH.y or branches.is_empty():
			_add_row(drawn.cells, zone, 1, not on_left, rows, _footprint)
			continue
		var top := zone.position.y
		for i in branches.size():
			var hall: float = branches[i]
			drawn.cells.append(["hall", Rect2(zone.position.x, hall, zone.size.x, HouseRules.WIDE_HALL)])
			if hall - top > 0.1:
				_add_row(drawn.cells, Rect2(zone.position.x, top, zone.size.x, hall - top), 0, false, rows, _footprint)
			var bottom := zone.end.y
			if i + 1 < branches.size():
				bottom = (hall + HouseRules.WIDE_HALL + branches[i + 1]) / 2.0
			top = hall + HouseRules.WIDE_HALL
			if bottom - top > 0.1:
				_add_row(drawn.cells, Rect2(zone.position.x, top, zone.size.x, bottom - top), 0, true, rows, _footprint)
			top = bottom


## Where the halls to the sides start, from front to back. They stay clear of
## the stairs. None when the block is too shallow.
func _branches(drawn: Dictionary, block: Rect2) -> PackedFloat32Array:
	var hall := HouseRules.WIDE_HALL
	var least := HouseRules.ROW_DEPTH.x
	var count := clampi(roundi(block.size.y / HouseRules.HALL_EVERY), 1, 5)
	var strip := block.size.y / count
	var found := PackedFloat32Array()
	for i in count:
		var low := block.position.y + strip * i
		var high := low + strip
		var choices := [low + (strip - hall) / 2.0, high - hall, low]
		if drawn.has("stairs"):
			choices.append_array([drawn.stairs.position.y - hall, drawn.stairs.end.y])
		for at: float in choices:
			var above := at - low
			var below := high - at - hall
			if above < -0.01 or below < -0.01 or (above > 0.01 and above < least) or (below > 0.01 and below < least):
				continue
			if drawn.has("stairs") and at < drawn.stairs.end.y - 0.01 and at + hall > drawn.stairs.position.y + 0.01:
				continue
			found.append(at)
			break
	return found


## A row of rooms along a hall. `along` is the axis it runs on, and `hall_first`
## says the hall is on its low side.
func _add_row(cells: Array, row: Rect2, along: int, hall_first: bool, rows: String, floor_area: float) -> void:
	var length := row.size[along]
	var depth := row.size[1 - along]
	# `from` and `to` run along the row, `near` and `far` away from the hall.
	var add := func(type: String, from: float, to: float, near: float, far: float, home: int) -> void:
		var low := near if hall_first else depth - far
		var corner := Vector2(from, low) if along == 0 else Vector2(low, from)
		var size := Vector2(to - from, far - near) if along == 0 else Vector2(far - near, to - from)
		cells.append([type, Rect2(row.position + corner, size), home])
	if rows == "flats":
		var wanted := maxf(HouseRules.FLAT_AREA, floor_area / HouseRules.MOST_FLATS)
		var count := maxi(1, roundi(length / clampf(wanted / depth, 7.0, 24.0)))
		for i in count:
			_homes += 1
			var from := length * i / count
			var to := length * (i + 1) / count
			FlatPlan.place_home(func(type: String, left: float, right: float, near: float, far: float) -> void:
				# Every other one is a mirror image.
				if i % 2 == 1:
					add.call(type, to - right, to - left, near, far, _homes)
				else:
					add.call(type, from + left, from + right, near, far, _homes)
			, to - from, depth)
		return
	var list: Array = HouseRules.ROWS[rows]
	var bigger := maxf(1.0, floor_area / HouseRules.MOST_ROOMS / 22.0)
	var at := _rng.randi_range(0, list.size() - 1)
	var chosen := []
	var total := 0.0
	while true:
		var entry: Array = list[at % list.size()]
		var width := 0.0
		for type: String in entry:
			width = maxf(width, maxf(HouseRules.ROOMS[type].side, HouseRules.ROOMS[type].area[1] * bigger / depth / entry.size()))
		if not chosen.is_empty() and total + width / 2.0 > length:
			break
		chosen.append([entry, width])
		total += width
		at += 1
	var from := 0.0
	for pair: Array in chosen:
		var to: float = from + pair[1] * length / total
		var entry: Array = pair[0]
		if entry.size() == 2 and depth < HouseRules.ROOMS[entry[0]].side + HouseRules.ROOMS[entry[1]].side:
			entry = [entry[0]]
		for n in entry.size():
			add.call(entry[n], from, to, depth * n / entry.size(), depth * (n + 1) / entry.size(), 0)
		from = to


## A big room at the street, and a strip of small ones behind it with the stairs.
func _sketch_shop(drawn: Dictionary, block: Rect2, rules: Dictionary) -> Dictionary:
	var size := block.size
	var back := clampf(size.y * _rng.randf_range(0.25, 0.35), 2.8, 7.0)
	if _floors > 1:
		back = maxf(back, _flight_length + _landing * 2.0)
	var deep := size.y - back >= HouseRules.SHOP_DEPTH
	var hall := HouseRules.WIDE_HALL + HouseRules.STAIR_WIDTH if _floors > 1 else 0.0
	drawn.spine = Rect2(block.position, Vector2(hall, size.y))
	if _floors > 1:
		if size.x - hall < HouseRules.ROW_DEPTH.x:
			return {}
		# In a corner, so the shop and the rooms upstairs stay in one piece.
		if _rng.randf() < 0.5:
			drawn.spine.position.x = block.end.x - hall
	if deep:
		var strip := Rect2(block.position.x, block.end.y - back, size.x, back)
		drawn.cells.append([rules.main, Rect2(block.position, Vector2(size.x, size.y - back))])
		if _floors > 1:
			_place_flight(drawn, strip.position.y + _landing, block)
			_add_hall(drawn, Rect2(drawn.spine.position.x, strip.position.y, hall, back))
			strip.size.x -= hall
			if drawn.spine.position.x < block.position.x + 0.1:
				strip.position.x += hall
		_add_row(drawn.cells, strip, 0, true, rules.back, _footprint)
		return drawn
	var floor_room := block
	if _floors > 1:
		_place_flight(drawn, block.position.y + _landing, block)
		floor_room.size.x -= hall
		if drawn.spine.position.x < block.position.x + 0.1:
			floor_room.position.x += hall
	# Too shallow for rooms behind the shop, so they go beside it.
	var beside := clampf(size.x * 0.25, 2.6, 6.0)
	var at_right: bool = _floors > 1 and drawn.spine.position.x < block.position.x + 0.1 or (_floors == 1 and _rng.randf() < 0.5)
	if floor_room.size.x - beside < HouseRules.SHOP_DEPTH:
		beside = 0.0
	var shop := floor_room
	shop.size.x -= beside
	if not at_right:
		shop.position.x += beside
	drawn.cells.append([rules.main, shop])
	if _floors > 1:
		_add_hall(drawn, drawn.spine)
	if beside > 0.0:
		_add_row(drawn.cells, Rect2(shop.end.x if at_right else floor_room.position.x, block.position.y, beside, size.y), 1, at_right, rules.back, _footprint)
	return drawn


## What sticks out of the main block of a building other than a house: more
## halls and rooms if it is big enough, or else rooms of a fair size.
func _add_other_wing(rooms: Array[Dictionary], shape: PackedVector2Array, doors: Array, depth: int) -> void:
	var rules: Dictionary = HouseRules.KINDS[_kind]
	var block := _main_block(shape)
	var short := minf(block.size.x, block.size.y)
	if rules.has("rows") and depth < 3 and short >= HouseRules.ROW_DEPTH.x + HouseRules.WIDE_HALL and block.get_area() >= HouseRules.FLAT_AREA:
		var view := { "outline": shape, "block": block }
		_cut_wings(view)
		var along := 0 if block.size.x > block.size.y else 1
		var cells := []
		var count := clampi(roundi(short / HouseRules.HALL_EVERY), 1, 3)
		var strip := short / count
		for i in count:
			var at := (strip - HouseRules.WIDE_HALL) / 2.0
			if at < HouseRules.ROW_DEPTH.x:
				at = strip - HouseRules.WIDE_HALL
			for piece: Array in [[0.0, at, "before"], [at, at + HouseRules.WIDE_HALL, "hall"], [at + HouseRules.WIDE_HALL, strip, "after"]]:
				if piece[1] - piece[0] < 0.1:
					continue
				var part := block
				part.position[1 - along] += strip * i + piece[0]
				part.size[1 - along] = piece[1] - piece[0]
				if piece[2] == "hall":
					cells.append(["hall", part])
				else:
					_add_row(cells, part, along, piece[2] == "after", rules.rows, _footprint)
		for cell: Array in cells:
			var parts := _parts_of(cell[1], view)
			if not parts.is_empty():
				rooms.append({ "type": cell[0], "parts": parts, "home": _home_of(cell) })
		for wing: PackedVector2Array in view.wings:
			_add_other_wing(rooms, wing, doors, depth + 1)
		return
	if rules.has("rows") and WorldMap._area(shape) <= HouseRules.WING_ROOM \
			and doors.any(func(d: Dictionary) -> bool: return d.front and _outline_distance(d.at, shape) < 0.1):
		rooms.append({ "type": "hall", "parts": [shape] as Array[PackedVector2Array], "home": 0 }) # the lobby
		return
	for piece in _cut_up(shape, HouseRules.WING_ROOM):
		var small := WorldMap._area(piece) <= HouseRules.ROOMS.storage.area[2]
		var type := "storage" if small else "stock"
		var home := 0
		if rules.get("rows", "") == "flats" and not small:
			type = "living"
			_homes += 1
			home = _homes
		elif rules.has("rows") and not small:
			type = HouseRules.ROWS[rules.rows][0][0]
		rooms.append({ "type": type, "parts": [piece] as Array[PackedVector2Array], "home": home })


static func _home_of(cell: Array) -> int:
	return cell[2] if cell.size() > 2 else 0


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
		if drawn.has("below") and cell[0] in ["bath", "half_bath", "ensuite"]:
			if not drawn.below.any(func(c: Array) -> bool: return c[0] in ["bath", "half_bath", "kitchen", "laundry"] and c[1].intersects(rect)):
				total += 5.0
	if drawn.program in ["only", "ground"] and not types.has("foyer"):
		total += HouseRules.NO_FOYER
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
		if view.has("garage"):
			# The garage often leaves a wing beside it, so both count for which rooms can
			# be reached. Wings are given their use later, and a sunroom can open off most.
			var beside := [["garage", WorldMap._bounds_of(view.garage)]]
			for wing: PackedVector2Array in view.wings:
				beside.append(["sunroom", WorldMap._bounds_of(wing)])
			beside = beside.filter(func(cell: Array) -> bool: return _rects_touch(cell[1], block) >= DOOR_ROOM)
			cells = cells + beside
			types = types + beside.map(func(cell: Array) -> String: return cell[0])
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
		var links := _link(types, cells.map(_home_of), shared)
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
static func _link(types: Array, homes: Array, shared: Dictionary) -> Dictionary:
	var pairs := {}
	var wrong := 0.0
	var root := types.find("hall")
	if root < 0:
		root = maxi(types.find("living"), 0)
	# A home has one door: into its entry, or its living room if it has none.
	var entries := {}
	for i in types.size():
		if types[i] == "entry" or (types[i] == "living" and not entries.has(homes[i])):
			entries[homes[i]] = types[i]
	var near := {}
	for pair: Vector2i in shared:
		near.get_or_add(pair.x, []).append(pair.y)
		near.get_or_add(pair.y, []).append(pair.x)
	var reached := { root: true }
	# The best way found so far into each room not reached yet: [cost, from].
	var ways := {}
	var newest := root
	while true:
		for other: int in near.get(newest, []):
			if reached.has(other):
				continue
			var cost := _door_cost(types, homes, newest, other)
			if types[newest] == "hall" and homes[other] > 0 and types[other] != entries.get(homes[other], types[other]):
				cost = maxf(cost, 100.0)
			if not ways.has(other) or cost < ways[other][0]:
				ways[other] = [cost, newest]
		var best := INF
		for other: int in ways:
			if ways[other][0] < best:
				best = ways[other][0]
				newest = other
		if best == INF:
			break
		var from: int = ways[newest][1]
		ways.erase(newest)
		reached[newest] = true
		wrong += best if best >= 60.0 else maxf(best, 0.0)
		pairs[Vector2i(mini(from, newest), maxi(from, newest))] = false
	for i in types.size():
		if types[i] != "stairs" and not reached.has(i):
			wrong += 120.0
	for pair: Vector2i in shared:
		if homes[pair.x] != homes[pair.y]:
			continue
		for open: Array in HouseRules.OPEN_BETWEEN:
			if open.has(types[pair.x]) and open.has(types[pair.y]) and types[pair.x] != types[pair.y]:
				pairs[pair] = true
	return { "pairs": pairs, "wrong": wrong }


## How wrong it is to enter one room from another. 0 is the best way in.
static func _door_cost(types: Array, homes: Array, from: int, to: int) -> float:
	if types[to] == "hall" and types[from] == "hall":
		return -1.0
	var cost := 60.0
	if HouseRules.ROOMS.has(types[to]):
		var rank: int = HouseRules.ROOMS[types[to]].from.find(types[from])
		if rank >= 0:
			cost = rank
		elif HouseRules.DEAD_ENDS.has(types[from]):
			cost = 90.0
	# Homes in a block of flats open off the hall, never into each other.
	if homes[from] != homes[to]:
		if homes[from] > 0 and homes[to] > 0:
			cost += 150.0
		elif not (types[from] == "hall" and HouseRules.HOME_ENTRY.has(types[to])):
			cost += 70.0
	return cost


# --- From sketch to walls ---

## The rooms of the best sketch, fitted to the real outline.
func _fit_rooms(drawn: Dictionary, view: Dictionary, level: int) -> Array[Dictionary]:
	var rooms: Array[Dictionary] = []
	var hall := {}
	for cell: Array in drawn.cells:
		var parts: Array[PackedVector2Array] = []
		if cell[0] == "stairs":
			parts = [WorldMap._rect_polygon(cell[1])]
		else:
			parts = _parts_of(cell[1], cell[3] if cell.size() > 3 else view)
		if parts.is_empty():
			continue
		if cell[0] == "hall" and not hall.is_empty():
			hall.parts.append_array(parts)
			continue
		var room := { "type": cell[0], "parts": parts, "home": _home_of(cell) }
		if cell[0] == "hall":
			hall = room
		rooms.append(room)
	if drawn.has("nooks"):
		for nook: PackedVector2Array in drawn.nooks:
			rooms.append({ "type": "storage", "parts": [nook] as Array[PackedVector2Array], "home": 0 })
	elif level == 0 and _kind == "house":
		_add_wings(rooms, view)
		if view.has("garage"):
			rooms.append({ "type": "garage", "parts": [view.garage] as Array[PackedVector2Array] })
	elif level == 0:
		for wing: PackedVector2Array in view.wings:
			_add_other_wing(rooms, wing, view.doors, 0)
	_split_halls(rooms)
	return rooms


## Whether a room's outer edge lies more than `most` from an outline somewhere. Rooms
## are square, so along a slanted wall an edge can also cross to the outside. A wall there
## would stick out through the face of the house, so it is left out unless the gap would show.
static func _strays(edge: Dictionary, outline: PackedVector2Array, most: float) -> bool:
	var off := 0.0
	var steps := ceili(edge.a.distance_to(edge.b) / 0.5)
	for i in steps + 1:
		var spot: Vector2 = edge.a.lerp(edge.b, float(i) / steps)
		var distance := _outline_distance(spot, outline)
		off = maxf(off, distance)
		if distance > 0.01 and not Geometry2D.is_point_in_polygon(spot, outline):
			most = 0.16
	return off > most


## Puts walls between the rooms, with doorways, and adds the floor to the plan.
func _add_level(half: Dictionary) -> void:
	var drawn: Dictionary = half.drawn
	var level: int = half.level
	var rooms: Array[Dictionary] = half.rooms
	var edges: Dictionary = half.edges
	var view: Dictionary = _views[drawn.view]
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
	var links := _link(rooms.map(func(r: Dictionary) -> String: return r.type), rooms.map(func(r: Dictionary) -> int: return r.get("home", 0)), shared)
	for n in edges.between.size():
		var edge: Dictionary = edges.between[n]
		var one: String = rooms[edge.pair.x].type
		var two: String = rooms[edge.pair.y].type
		if (one == "stairs" and two in ["hall", "foyer"]) or (one in ["hall", "foyer"] and two == "stairs"):
			continue # open, or railed off with the stairs
		var wall: Dictionary = add_wall.call(edge.a, edge.b)
		if links.pairs.has(edge.pair) and longest.get(edge.pair, -1) == n:
			var length: float = wall.a.distance_to(wall.b)
			wall.door = true
			wall.door_width = WorldMap.DOOR_WIDTH
			if links.pairs[edge.pair]:
				wall.door_width = clampf(length - 0.8, WorldMap.DOOR_WIDTH, HouseRules.OPENING_WIDTH * WorldMap.SCALE)
			var spare: float = maxf(length - wall.door_width - 0.6, 0.0) / 2.0
			wall.door_at = (wall.a + wall.b) / 2.0 + (wall.b - wall.a) / length * spare * (0.0 if drawn.has("nooks") else _rng.randf_range(-0.7, 0.7))
	if level > 0:
		# Not from the rooms' edges, which stop short of a slightly slanted wall
		# and would leave steps and gaps.
		if upper_outline.is_empty():
			# Flats have homes in their wings on every floor.
			upper_outline = _outline_above(_outline, view.merged({ "wings": [] }, true) if drawn.has("nooks") else view)
		for i in upper_outline.size():
			walls.append({ "a": upper_outline[i - 1], "b": upper_outline[i], "door": false, "level": level, "outer": true,
					"reach": WorldMap.corner_reach(upper_outline, i),
					"miters": [WorldMap.corner_miter(upper_outline, i - 1), WorldMap.corner_miter(upper_outline, i)] })
		# Walls for the few places where a room ends well inside the outline.
		var shape: PackedVector2Array = view.frame * upper_outline
		for edge: Dictionary in edges.outer:
			if _strays(edge, shape, 0.06 if rooms[edge.room].type == "stairs" else 0.1):
				add_wall.call(edge.a, edge.b)
	else:
		# Where the outline bulges out beside the stairs, a wall closes the gap.
		for edge: Dictionary in edges.outer:
			if rooms[edge.room].type == "stairs" and _strays(edge, view.outline, 0.06):
				add_wall.call(edge.a, edge.b)
		_clear_outside_doors(walls, _outer_walls)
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
		if level == HouseRules.OWN_FLOORS - 1:
			# The same stairs go on up through the floors that repeat this one.
			for above in range(level + 1, _floors - 1):
				stairs.append(stairs[-1].merged({ "level": above }, true))
	if drawn.has("nooks") or _stacked:
		windows.append(FlatPlan.windows(rooms, edges.outer, to_world, walls.filter(func(w: Dictionary) -> bool: return w.get("outer", false)) if level > 0 else _outer_walls))
	levels.append({ "rooms": rooms, "walls": walls, "bent": links.wrong })


## The outline without the wings of a view, in world units.
static func _outline_above(outline: PackedVector2Array, view: Dictionary) -> PackedVector2Array:
	var to_world: Transform2D = (view.frame as Transform2D).affine_inverse()
	var middle: Vector2 = view.block.get_center()
	var shape: PackedVector2Array = view.outline
	for wing: PackedVector2Array in view.wings:
		shape = _piece_around(middle, Geometry2D.clip_polygons(shape, wing), shape)
	if not view.wings.is_empty():
		# Shrinking and growing back loses the slivers that cutting leaves behind.
		var core := _piece_around(middle, Geometry2D.offset_polygon(shape, -0.15, Geometry2D.JOIN_MITER), shape)
		var grown := _piece_around(middle, Geometry2D.offset_polygon(core, 0.151, Geometry2D.JOIN_MITER), shape)
		shape = _piece_around(middle, Geometry2D.intersect_polygons(grown, shape), shape)
	var points := PackedVector2Array()
	for point in shape:
		var at := to_world * point
		# Exactly on the corners of the walls below, which cutting moved a hair.
		for corner in outline:
			if corner.distance_to(at) < 0.03:
				at = corner
		if points.is_empty() or minf(points[-1].distance_to(at), points[0].distance_to(at)) > 0.03:
			points.append(at)
	# A wing cut off a hand's width beside a corner would leave a kink there. Wider
	# ones stay, since straightening them would push the wall into a room.
	for i in range(points.size() - 1, -1, -1):
		if points.size() > 3 and not outline.has(points[i]):
			for next: Vector2 in [points[i - 1], points[(i + 1) % points.size()]]:
				if next.distance_to(points[i]) < 0.15 and outline.has(next):
					points.remove_at(i)
					break
	# Points in the middle of a straight wall would only split it.
	for i in range(points.size() - 1, -1, -1):
		var before := points[i - 1]
		var after := points[(i + 1) % points.size()]
		if points.size() > 3 and Geometry2D.get_closest_point_to_segment(points[i], before, after).distance_to(points[i]) < 0.005:
			points.remove_at(i)
	return points


## The polygon a point is in, or `otherwise`.
static func _piece_around(point: Vector2, pieces: Array[PackedVector2Array], otherwise: PackedVector2Array) -> PackedVector2Array:
	for piece in pieces:
		if not Geometry2D.is_polygon_clockwise(piece) and Geometry2D.is_point_in_polygon(point, piece):
			return piece
	return otherwise


## A cell cut to the real outline, with the bumps beside it.
static func _parts_of(cell: Rect2, view: Dictionary) -> Array[PackedVector2Array]:
	var parts: Array[PackedVector2Array] = []
	for piece in Geometry2D.intersect_polygons(WorldMap._rect_polygon(cell), view.outline):
		parts.append(piece)
	parts.append_array(_bumps_beside(cell, view.block, view.bumps))
	return parts


## Halves a shape across until no piece is bigger than `most`.
static func _cut_up(shape: PackedVector2Array, most: float) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = [shape]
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
	return pieces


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
	var has := func(type: String) -> bool: return rooms.any(func(r: Dictionary) -> bool: return r.type == type)
	for i in view.wings.size():
		for piece in _cut_up(view.wings[i], HouseRules.HOUSE_WING_ROOM):
			var area := WorldMap._area(piece)
			var box := WorldMap._bounds_of(piece).size
			var short := minf(box.x, box.y)
			var doors: Array = view.doors.filter(func(d: Dictionary) -> bool: return _outline_distance(d.at, piece) < 0.1)
			var choices := ["foyer", "family", "sunroom"]
			if not doors.any(func(d: Dictionary) -> bool: return d.front):
				choices = ["family"]
				if not has.call("dining"):
					choices.append("sunroom")
				if doors.is_empty():
					choices.append_array(["office", "laundry", "dining"])
				choices.append("sunroom")
				if doors.is_empty():
					choices.append_array(["bedroom", "closet"])
			choices.push_front("living") # a small house beside a garage may lack one
			var chosen := "storage"
			var have := {}
			for room in rooms:
				have[room.type] = have.get(room.type, 0) + 1
			for type: String in choices:
				var room: Dictionary = HouseRules.ROOMS[type]
				if _may_have(have, type) and area >= room.area[0] and area <= room.area[2] and short >= room.side:
					chosen = type
					break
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
		if not outer.door or outer.has("garage"):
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
