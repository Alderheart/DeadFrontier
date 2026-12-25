class_name Furniture
extends RefCounted
## Furnishes one building. FurnitureRules says which furniture may stand in which
## kinds of room, and this lays it out. The same plan and seed always give the
## same furniture.
##
## How a room is furnished:
## 1. Its biggest part is turned so its walls line up with the axes, and the
##    space in front of every doorway is kept clear.
## 2. What such a room always has goes in first: a couch facing the TV, a bed with
##    its head to a wall, a table in the middle.
## 3. Extras follow, as the seed picks them, until the room is full enough.
## 4. A thing only stays where people can still walk from each doorway to the rest
##    of the room around it. Otherwise another place is tried, or a smaller one.
## Everything here is measured in the models' own units. SIZE says how much bigger
## the game draws them, so all furniture can be resized with that one number.
##
## A new arrangement is a function named _place_<name>, named in FurnitureRules. It
## gets the kind of room, puts its solid parts in with _put() and returns its pieces, or
## none when it does not fit.

## World units per unit of the models. Mark found them 10% too small, twice.
const SIZE := 1.21
const RUG_PICTURE := preload("res://map/houses/rugs.png")
## How far a painting hangs off the middle of its wall, in world units.
const PAINTING_OFF := MapChunk.WALL_THICKNESS / 2.0 + 0.02
## Just above the floor of a room, which lies at 0.03, and under any blood.
const RUG_HEIGHT := 0.037
# Sizes as made by tools/make_furniture.gd.
const SEAT := 0.78
const ARM := 0.2
const COUCH_DEPTH := 0.95
const TV_DEPTH := 0.42
const PEW_SEAT := 1.2
const PEW_END := 0.08
const PEW_DEPTH := 0.62
## From the back of the cross to the wall's middle line.
const CROSS_OFF := MapChunk.WALL_THICKNESS / 2.0 / SIZE
## From the middle of a wall to where furniture may start.
const WALL_GAP := 0.18 / SIZE
## How far into the room a doorway is kept clear.
const DOOR_CLEAR := 1.2 / SIZE
## People need this much from their middle to anything solid.
const WALKER := 0.56 / SIZE
## The space people get beside a table, or behind a couch away from the wall.
const LANE := 1.15 / SIZE
const GRID := 0.4 / SIZE

## Turns a picture that lies on the floor to hang on a wall, facing -Z as furniture
## does, with its left side at +X.
const HUNG := Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN)

## One entry per floor: { "pieces": [{ "kind", "at", "turn", "tint" }], "solids":
## [{ "at", "half", "turn", "height" }], "rugs": [{ "kind", "at", "turn" }],
## "paintings": the same, "switches": [{ "at", "turn" }] }. `turn` is about the Y axis, and turn 0
## faces -Z, as with StreetObjects.
var levels: Array[Dictionary] = []

## Level -> its containers, and which one each piece belongs to, by its number.
var _containers := {}
var _container_of := {}

## The triangles of each piece, read from the model once.
static var _parts := {}
## Piece and tint -> the vertex colors _tinted() gave them.
static var _colored := {}

var _rng := RandomNumberGenerator.new()
var _plan: HousePlan
var _turn := 0.0
## What the pieces that have no colour of their own are tinted with.
var _tints := {}
var _wood := Color.WHITE
## Rooms still to do: [level, room].
var _to_do: Array = []
## Rooms that still need a light switch, the same way.
var _dark: Array = []
var _walls: Array = []
var _windows: Array = []
## The outlines of the cars in the building's garage.
var _cars: Array = []

# The room being furnished: its floor and kind, what may still go in, and what has.
var _level := 0
var _type := ""
var _steps: Array[Array] = []
var _pieces := []
# Its shape, turned by -_turn and measured in the models' units.
var _shape: PackedVector2Array
## The part of it between the walls.
var _inner: Rect2
## Kept clear for doorways, and where someone stands who comes in by each.
var _clear: Array[Rect2] = []
var _entries: PackedVector2Array
## The way into the room through the building's front door, or zero without it.
var _way_in := Vector2.ZERO
## The floor in front of each window, where nothing tall should stand.
var _lit: Array[Rect2] = []
var _solids: Array[Rect2] = []
## Good places for a rug, as [middle, way its long side faces, what may stand on it].
var _rug_spots: Array[Array] = []
var _rugs: Array[Dictionary] = []
## Where a coffee table goes, as [middle, way the couch faces, what is kept clear for the
## screen], or nothing without a couch.
var _table_spot := []
## What cars take up of a garage, and how much of the floor they already cut off.
var _parked: Array[Rect2] = []
var _cut_off := Vector2i.ZERO
## Beside the ends of the couch, as [middle, way it faces].
var _couch_ends: Array[Array] = []
var _paintings: Array[Dictionary] = []


## `walls` and `windows` hold those of each floor, as WorldMap.walls_on() and
## windows_on() give them, and `cars` those in its garage. With `only`, just that floor is
## furnished, for one high up in a tower. Call work() until it returns true.
func _init(plan: HousePlan, walls: Array, windows: Array, seed_value: int, cars := [], only := -1) -> void:
	_rng.seed = seed_value
	_plan = plan
	_turn = plan.turn
	_walls = walls
	_windows = windows
	_cars = cars.map(func(car: Dictionary) -> PackedVector2Array: return car.outline)
	_wood = _any(FurnitureRules.WOODS)
	_tints = { "": Color.WHITE, "wood": _wood, "cabinet": _any(FurnitureRules.CABINETS), "worktop": _any(FurnitureRules.WORKTOPS), "cloth": _cloth(), "metal": _any(FurnitureRules.METALS) }
	for level in plan.levels.size() if only < 0 else only + 1:
		levels.append({ "pieces": [], "solids": [], "rugs": [], "paintings": [], "switches": [] })
		if only >= 0 and level != only:
			continue
		for room: Dictionary in plan.on_floor(level).rooms:
			if FurnitureRules.furnishes(room.type):
				_to_do.append([level, room])
			if not room.type in FurnitureRules.NO_SWITCH:
				_dark.append([level, room])


## Puts in the next piece of furniture, a millisecond or less. True when all
## rooms are done.
func work() -> bool:
	if not _steps.is_empty():
		_take_step(_steps.pop_front())
		if _steps.is_empty():
			_finish_room()
	elif not _to_do.is_empty():
		var next: Array = _to_do.pop_front()
		_level = next[0]
		if _look_at(next[1], _level):
			_park(next[1].type)
			_plan_room(next[1].type)
	elif not _dark.is_empty():
		var next: Array = _dark.pop_front()
		_place_switch(next[0], next[1])
	return _to_do.is_empty() and _steps.is_empty() and _dark.is_empty()


## True when a spot is inside or this close to something solid.
func blocks(spot: Vector2, level: int, margin: float) -> bool:
	if level >= levels.size():
		return false
	for solid: Dictionary in levels[level].solids:
		var off: Vector2 = (spot - solid.at).rotated(solid.turn).abs() - solid.half
		if off.max(Vector2.ZERO).length() < margin:
			return true
	return false


# --- What goes in ---

## Picks what may go in the room being looked at. Things that always stand along
## the walls together, as in a bathroom, are one step.
func _plan_room(type: String) -> void:
	_type = type
	var together := []
	var extras := []
	var flat := []
	for rule: Array in FurnitureRules.items_for(type):
		var count := 1 if rule[3] <= 0.0 else clampi(int(_inner.get_area() / rule[3]), 1, rule[2])
		for i in count:
			if rule[1] < 1.0:
				if _rng.randf() >= rule[1]:
					continue
				if FurnitureRules.ITEMS[rule[0]].get("flat", false):
					flat.append([rule[0]])
				else:
					extras.append([_rng.randf(), rule[0]])
			elif FurnitureRules.ITEMS[rule[0]].place == "wall":
				together.append(rule[0])
			else:
				_steps.append([rule[0]])
	if not together.is_empty():
		_steps.append(together)
	extras.sort()
	for extra: Array in extras:
		_steps.append([extra[1]])
	_steps.append_array(flat)


## Puts in what one step holds, if it fits.
func _take_step(items: Array) -> void:
	if _taken() > FurnitureRules.FULL and not FurnitureRules.ITEMS[items[0]].get("flat", false):
		return
	var place: String = FurnitureRules.ITEMS[items[0]].place
	_pieces.append_array(_place_together(items) if place == "wall" else call("_place_" + place, _type))


## Turns what was put in the room back to where it is in the world.
func _finish_room() -> void:
	for piece: Dictionary in _pieces:
		piece.at = piece.at.rotated(_turn) * SIZE
		piece.turn -= _turn
		levels[_level].pieces.append(piece)
	_pieces.clear()
	for rug in _rugs:
		levels[_level].rugs.append({ "kind": rug.kind, "at": rug.at.rotated(_turn) * SIZE, "turn": rug.turn - _turn })
	_rugs.clear()
	levels[_level].paintings.append_array(_paintings)
	_paintings.clear()
	for solid in _solids:
		levels[_level].solids.append({ "at": solid.get_center().rotated(_turn) * SIZE, "half": solid.size / 2.0 * SIZE, "turn": -_turn, "height": 0.9 * SIZE })


## How much of the room's floor has something on it, from 0 to 1.
func _taken() -> float:
	var area := 0.0
	for solid in _solids:
		area += solid.get_area()
	return area / _inner.get_area()


## What a part is tinted with. Wood and the like match all over the house.
func _tint(part: String) -> Color:
	return _any(FurnitureRules.VASES) if part == "vase" else _tints[part]


func _any(colors: Array) -> Color:
	return Color(colors[_rng.randi_range(0, colors.size() - 1)])


# --- The room ---

## Measures a room. False when it is too odd to furnish.
func _look_at(room: Dictionary, level: int) -> bool:
	_shape = PackedVector2Array()
	_clear.clear()
	_entries = PackedVector2Array()
	_way_in = Vector2.ZERO
	_solids.clear()
	_rug_spots.clear()
	_table_spot = []
	_couch_ends.clear()
	for part: PackedVector2Array in room.parts:
		if _shape.is_empty() or WorldMap._area(part) > WorldMap._area(_shape):
			_shape = part
	var turned := Transform2D(-_turn, Vector2.ZERO).scaled(Vector2.ONE / SIZE)
	_shape = turned * _shape
	_inner = WorldMap._bounds_of(_shape).grow(-WALL_GAP)
	if _inner.size.x < 1.1 or _inner.size.y < 1.1:
		return false
	for wall: Dictionary in _walls[level]:
		if not wall.door:
			continue
		var at: Vector2 = wall.door_at.rotated(-_turn) / SIZE
		if not _inner.grow(1.0).has_point(at):
			continue
		var out: Vector2 = (wall.b - wall.a).rotated(-_turn).orthogonal().normalized()
		for side: float in [-1.0, 1.0]:
			# Also one into a small part of the room, right beside the biggest.
			var step := at + out * side * 0.4 / SIZE
			if not room.parts.any(func(part: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(step, turned * part)):
				continue
			var half: float = (wall.get("door_width", WorldMap.DOOR_WIDTH) / 2.0 + 0.15) / SIZE
			var along := out.orthogonal() * half
			_keep_clear(at, along, out * side)
			if wall.get("front", false):
				_way_in = out * side
	# So is the foot of the stairs, which may be in the foyer.
	for flight in _plan.flights_at(level):
		var foot: Vector2 = ((flight.foot_a + flight.foot_b) / 2.0).rotated(-_turn) / SIZE
		if flight.level == level and _inner.grow(0.5).has_point(foot):
			var up: Vector2 = flight.run.rotated(-_turn).normalized()
			if Geometry2D.is_point_in_polygon(foot - up * 0.4 / SIZE, _shape):
				_keep_clear(foot, (flight.foot_b - flight.foot_a).rotated(-_turn) / 2.0 / SIZE, -up)
	_lit.clear()
	for window: Dictionary in _windows[level]:
		var into: Vector2 = -window.out.rotated(-_turn) / SIZE
		var a: Vector2 = window.a.rotated(-_turn) / SIZE
		var b: Vector2 = window.b.rotated(-_turn) / SIZE
		if Geometry2D.is_point_in_polygon((a + b) / 2.0 + into * 0.4, _shape):
			_lit.append(Rect2(a, Vector2.ZERO).expand(b).expand(a + into * 0.7).expand(b + into * 0.7))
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


## Has furniture make way for the cars in a garage. They may already leave corners that
## nobody can get to, so only what furniture would add to that counts.
func _park(type: String) -> void:
	_parked.clear()
	_cut_off = Vector2i.ZERO
	if type != "garage" or _cars.is_empty():
		return
	for car: PackedVector2Array in _cars:
		_parked.append(WorldMap._bounds_of(Transform2D(-_turn, Vector2.ZERO).scaled(Vector2.ONE / SIZE) * car))
	_cut_off = _count_cut_off()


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
	for other in _solids + _parked:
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
	var cut := _count_cut_off()
	return cut.x <= _cut_off.x and cut.y <= _cut_off.y


## How many doorways, and how many squares of open floor, cannot be reached from the
## first doorway that is free.
func _count_cut_off() -> Vector2i:
	var floor_space := _inner.grow(WALL_GAP - WALKER)
	if not floor_space.has_area():
		return Vector2i.ZERO
	var step := maxf(GRID, sqrt(floor_space.get_area() / 500.0))
	var columns := floori(floor_space.size.x / step) + 1
	var rows := floori(floor_space.size.y / step) + 1
	var open := PackedByteArray()
	open.resize(columns * rows)
	open.fill(1)
	for solid in _solids + _parked:
		var low := ((solid.position - Vector2.ONE * WALKER - floor_space.position) / step).ceil()
		var high := ((solid.end + Vector2.ONE * WALKER - floor_space.position) / step).floor()
		for y in range(maxi(int(low.y), 0), mini(int(high.y), rows - 1) + 1):
			for x in range(maxi(int(low.x), 0), mini(int(high.x), columns - 1) + 1):
				open[y * columns + x] = 0
	var free := open.count(1)
	var starts := PackedInt32Array()
	var shut := 0
	for entry in _entries:
		var cell := ((entry - floor_space.position) / step).round().clamp(Vector2.ZERO, Vector2(columns - 1, rows - 1))
		var index := int(cell.y) * columns + int(cell.x)
		if open[index] == 0:
			shut += 1
		else:
			starts.append(index)
	# Already too many, so there is no need to look further.
	if starts.is_empty() or (shut > _cut_off.x and _parked.is_empty()):
		return Vector2i(shut, 0)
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
		shut += int(open[start] != 2)
	return Vector2i(shut, free - queue.size())


# --- Arrangements ---
# Each returns its pieces, in the turned room. A "spot" is a place to put a group
# of pieces: its middle, and the way it faces. In a group, -Y is ahead.

## A piece in a group standing at `spot` and facing `ahead`.
static func _piece(kind: String, spot: Vector2, ahead: Vector2, offset: Vector2, turn := 0.0, tint := Color.WHITE) -> Dictionary:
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
	return _any(FurnitureRules.CLOTH).lightened(0.35)


## A bed with its head to a wall, and a nightstand on each side if there is room.
func _place_bed(type: String) -> Array:
	var big: bool = type == "main_bedroom" or _inner.get_area() > 40.0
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
				# Across the foot of a big bed, or beside a small one.
				var middle := at + ahead * 0.75
				if not double:
					middle += ahead.orthogonal() * -hand * (half + 0.95)
				_rug_spots.append([middle, ahead if double else ahead.orthogonal(), _solids.duplicate()])
				var lamp := "Nightstand" if _rng.randf() < 0.75 else "NightstandPlain"
				for side: float in [-1.0, 1.0]:
					if stands == 2 or (stands == 1 and side == hand):
						for part: String in [lamp] + FurnitureRules.NIGHTSTAND_DRAWERS:
							pieces.append(_piece(part, at, ahead, Vector2(side * (half + STAND / 2.0), 0.86), 0.0, _wood))
				return pieces
	return []


const SLIDES := [0.0, -0.2, 0.2, -0.4, 0.4, -0.6, 0.6, -0.8, 0.8, -1.0, 1.0]


## Stands things with their backs to the walls, each with room to use it. They all
## go in or none do.
func _place_together(items: Array) -> Array:
	var wanted := []
	for item: String in items:
		var kinds: Array = FurnitureRules.ITEMS[item].kinds.duplicate()
		if not FurnitureRules.ITEMS[item].get("biggest", false):
			for i in kinds.size():
				var other := _rng.randi_range(i, kinds.size() - 1)
				var kept: Dictionary = kinds[i]
				kinds[i] = kinds[other]
				kinds[other] = kept
		wanted.append(kinds)
	# With the first kind of each, then with the next, which may be smaller.
	var most: int = wanted.map(func(kinds: Array) -> int: return kinds.size()).max()
	for n in most:
		var kinds := []
		var spots := []
		for i in items.size():
			var kind: Dictionary = wanted[i][mini(n, wanted[i].size() - 1)]
			var corner: bool = FurnitureRules.ITEMS[items[i]].get("corner", false)
			kinds.append(kind)
			var ways := _wall_spots(kind.size.x, func(slide: float) -> float: return 2.0 - absf(slide) * 2.0 if corner else 0.0, SLIDES)
			if FurnitureRules.ITEMS[items[i]].get("tall", false):
				var half: Vector2 = kind.size / 2.0
				var hiding := func(spot: Array) -> bool: return _hides_window(_box(_at_wall(spot[0], spot[1]) + spot[0] * half.y, spot[0], -half, half))
				var needed: bool = FurnitureRules.ITEMS[items[i]].rooms[_type][0] >= 1.0
				ways = ways.filter(func(spot: Array) -> bool: return not hiding.call(spot)) + (ways.filter(hiding) if needed else [])
			spots.append(ways)
		var pieces := _fit_together(kinds, spots, [0])
		if not pieces.is_empty():
			return pieces
	return []


## Places the first thing wanted, then the others around it, going back to
## another spot when they do not all fit. `tries` holds how many were tried.
func _fit_together(kinds: Array, spots: Array, tries: Array) -> Array:
	var kind: Dictionary = kinds[0]
	var half: Vector2 = kind.size / 2.0
	for spot: Array in spots[0]:
		if tries[0] > 60:
			break
		var ahead: Vector2 = spot[0]
		var at: Vector2 = _at_wall(ahead, spot[1]) + ahead * half.y
		var solid := _box(at, ahead, -half, half)
		# Where someone stands to use it.
		var front := _box(at, ahead, Vector2(-0.25, -half.y - 0.5), Vector2(0.25, -half.y - 0.02))
		if not _fits(solid) or not _inner.encloses(front) or _solids.any(func(other: Rect2) -> bool: return other.intersects(front)):
			continue
		tries[0] += 1
		if not _put([solid] as Array[Rect2]):
			continue
		_clear.append(front)
		var pieces: Array = kind.pieces.map(func(part: Array) -> Dictionary: return _piece(part[0], at, ahead, Vector2.ZERO, 0.0, _tint(part[1])))
		if kinds.size() == 1:
			return pieces
		var others := _fit_together(kinds.slice(1), spots.slice(1), tries)
		if not others.is_empty():
			return pieces + others
		_clear.pop_back()
		_solids.pop_back()
	return []


## True when something tall there would stand in front of a window.
func _hides_window(solid: Rect2) -> bool:
	return _lit.any(func(window: Rect2) -> bool: return window.intersects(solid))


## A desk with a computer and an office chair. It looks at a wall, or out into a
## bigger room with the chair behind it.
func _place_desk(_type: String) -> Array:
	const DESK := Vector2(1.5, 0.7)
	const CHAIR := 0.34
	var tint := _cloth()
	var out := _rng.randf() < 0.45
	for turned: bool in [out, not out]:
		var deep := DESK.y + CHAIR * 2.0 + 0.15
		for spot: Array in _wall_spots(DESK.x, func(_slide: float) -> float: return 0.0):
			var wall: Vector2 = spot[0]
			if turned and _reach(wall).y < deep + LANE:
				continue
			# The way the desk faces is the side the chair is on.
			var ahead := -wall if turned else wall
			var at := _at_wall(wall, spot[1]) + wall * (deep - DESK.y / 2.0 if turned else DESK.y / 2.0)
			var solids: Array[Rect2] = [_box(at, ahead, -DESK / 2.0, DESK / 2.0)]
			solids.append(_box(at, ahead, Vector2(-CHAIR, -deep + DESK.y / 2.0), Vector2(CHAIR, -DESK.y / 2.0)))
			if not _put(solids):
				continue
			var chair := Vector2(_rng.randf_range(-0.05, 0.05), -DESK.y / 2.0 - _rng.randf_range(0.36, 0.46))
			var pieces := [_piece("Desk", at, ahead, Vector2.ZERO, 0.0, _wood), _piece("Computer", at, ahead, Vector2.ZERO),
					_piece("OfficeChair", at, ahead, chair, PI + _rng.randf_range(-0.5, 0.5), tint)]
			for drawer: String in FurnitureRules.DESK_DRAWERS:
				pieces.append(_piece(drawer, at, ahead, Vector2.ZERO, 0.0, _wood))
			return pieces
	return []


## One seat of a couch, by a wall.
func _place_armchair(_type: String) -> Array:
	var look := { "style": _rng.randi_range(0, 2), "tint": _cloth() }
	for spot: Array in _wall_spots(SEAT + ARM * 2.0, func(slide: float) -> float: return 1.0 - absf(slide)):
		var made := _couch(_at_wall(spot[0], spot[1]) + spot[0] * COUCH_DEPTH / 2.0, spot[0], 1, look, 0.0)
		if _put(made.solids):
			return made.pieces
	return []


## Counters along one wall, round a corner, or on two walls, with a fridge, a sink
## and a stove among them. A bigger kitchen gets more counters.
func _place_counters(_type: String) -> Array:
	var free := []
	for quarter in 4:
		for stretch: Vector2 in _free_walls(Vector2.UP.rotated(quarter * PI / 2.0).round()):
			free.append([quarter, stretch])
	var ways := []
	for one: Array in free:
		ways.append([[one], _rng.randf() + 0.4])
		for two: Array in free:
			if one == two:
				continue
			# The next wall starts in the corner where this one ends.
			var ahead := Vector2.UP.rotated(one[0] * PI / 2.0).round()
			var beside := Vector2.UP.rotated(two[0] * PI / 2.0).round()
			var corner: bool = two[0] == (one[0] + 3) % 4 and one[1].y > _reach(ahead).x / 2.0 - 0.2 and two[1].x < -_reach(beside).x / 2.0 + 0.2
			ways.append([[one, two], _rng.randf() + (0.0 if corner else 2.0), corner])
	var usual := clampi(int(_inner.get_area() / 6.0) + _rng.randi_range(-1, 1), 2, 8)
	for way: Array in ways:
		# Walls too short for all the counters come later.
		var long: float = way[0].reduce(func(sum: float, one: Array) -> float: return sum + one[1].y - one[1].x, 0.0)
		way[1] += maxf(0.0, (usual + 3) * 0.7 - long) * 0.8
	ways.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	for counters: int in [usual, usual * 2 / 3, usual / 3, 0]:
		for way: Array in ways:
			var pieces := _lay_counters(way[0], way.size() > 2 and way[2], counters)
			if not pieces.is_empty():
				return pieces
	return []


## The stretches of a wall that counters can stand along, as (from, to).
func _free_walls(ahead: Vector2) -> Array[Vector2]:
	const STEP := 0.15
	var half := _reach(ahead).x / 2.0
	var found: Array[Vector2] = []
	var from := INF
	var steps := floori(half * 2.0 / STEP)
	for i in steps + 1:
		var slide := -half + i * STEP
		var open := i < steps and _fits(_box(_at_wall(ahead, slide), ahead, Vector2(0.0, -FurnitureRules.COUNTER_DEPTH), Vector2(STEP, 0.0)))
		if open and from == INF:
			from = slide
		elif not open and from != INF:
			# The last step may be shorter than the others.
			var to := half if i == steps else slide
			if to - from > 0.7:
				found.append(Vector2(from, to))
			from = INF
	return found


## Lays counters along the stretches of wall in `along`, `spare` more than what a
## kitchen needs. None when they do not fit.
func _lay_counters(along: Array, corner: bool, spare: int) -> Array:
	const DEPTH := FurnitureRules.COUNTER_DEPTH
	var needs := ["fridge", "sink", "stove"]
	if _rng.randf() < 0.5:
		needs = ["fridge", "stove", "sink"]
	var rows: Array[Array] = [needs]
	if along.size() > 1:
		rows = [needs.slice(0, 2), needs.slice(2)]
	var rooms: Array[float] = []
	for i in rows.size():
		var stretch: Vector2 = along[i][1]
		var room := stretch.y - stretch.x - (DEPTH if corner else 0.0)
		for need: String in rows[i]:
			room -= FurnitureRules.COUNTERS[need][0]
		if room < 0.0:
			return []
		rooms.append(room)
	# A cupboard up to the ceiling goes at the end, on the far side of the fridge.
	if spare > 2 and rooms[0] >= 1.4 and _rng.randf() < FurnitureRules.PANTRY:
		rows[0].push_front("pantry")
		rooms[0] -= 0.7
		spare -= 1
	# Counters go between what there is and at the ends, never beyond the fridge.
	for n in spare:
		var i: int = 0 if rows.size() == 1 or rooms[0] > rooms[1] else 1
		if rooms[i] < 0.7:
			break
		rooms[i] -= 0.7
		var row: Array = rows[i]
		var best := row.size()
		for gap in range(row.find("fridge") + 1, row.size()):
			if gap > 0 and not _is_counter(row[gap - 1]) and not _is_counter(row[gap]):
				best = gap
				break
		# There are always drawers, and one microwave is enough.
		var kinds := ["drawers", "drawers", "cupboard"] if rows.any(func(other: Array) -> bool: return other.has("microwave")) else ["drawers", "cupboard", "microwave"]
		row.insert(best, "drawers" if n == 0 else kinds[_rng.randi_range(0, 2)])
	if _rng.randf() < FurnitureRules.DISHWASHER:
		_add_dishwasher(rows)
	var solids: Array[Rect2] = []
	var pieces := []
	var fronts: Array[Rect2] = []
	for i in rows.size():
		var ahead := Vector2.UP.rotated(along[i][0] * PI / 2.0).round()
		var row: Array = rows[i]
		var stretch: Vector2 = along[i][1]
		var long := 0.0
		for part: String in row:
			long += FurnitureRules.COUNTERS[part][0]
		var from := stretch.x + _rng.randi_range(0, 2) / 2.0 * (stretch.y - stretch.x - long)
		if corner:
			from = stretch.y - DEPTH - long if i == 0 else stretch.x + DEPTH
		else:
			if _rng.randf() < 0.5:
				row.reverse()
			if _tall_hides_window(row, ahead, from):
				row.reverse()
				if _tall_hides_window(row, ahead, from):
					row.reverse() # no better
		var to := from + long
		for part: String in row:
			var wide: float = FurnitureRules.COUNTERS[part][0]
			pieces.append_array(_counter(part, ahead, from + wide / 2.0))
			from += wide
		if corner and i == 0:
			pieces.append_array(_counter("corner", ahead, stretch.y - DEPTH / 2.0))
			to = stretch.y
		var wall := _at_wall(ahead, 0.0)
		var turn := DEPTH if corner and i == 0 else 0.0
		solids.append(_box(wall, ahead, Vector2(to - long - turn, -DEPTH), Vector2(to, 0.0)))
		fronts.append(_box(wall, ahead, Vector2(to - long - turn, -DEPTH - 1.0), Vector2(to - turn, -DEPTH - 0.02)))
	# Two rows across from each other need room between them.
	for i in rows.size():
		if not _inner.grow(0.01).encloses(fronts[i]) or solids.any(func(other: Rect2) -> bool: return other.grow(-0.03).intersects(fronts[i])):
			return []
	if not _put(solids):
		return []
	_clear.append_array(fronts)
	return pieces


## Puts a dishwasher in place of a counter beside the sink, if there is another counter,
## which then gets drawers if none are left.
static func _add_dishwasher(rows: Array[Array]) -> void:
	var counters := []
	for row in rows:
		for i in row.size():
			if _is_counter(row[i]):
				var beside: bool = "sink" in [row[i - 1] if i > 0 else "", row[i + 1] if i + 1 < row.size() else ""]
				counters.append([row, i, beside])
	var places := counters.filter(func(one: Array) -> bool: return one[2] and one[0][one[1]] != "microwave")
	if places.is_empty() or counters.size() < 2:
		return
	var place: Array = places[0]
	place[0][place[1]] = "dishwasher"
	if not rows.any(func(row: Array) -> bool: return row.has("drawers")):
		var other: Array = counters[0] if counters[0] != place else counters[1]
		other[0][other[1]] = "drawers"


static func _is_counter(part: String) -> bool:
	return part in ["drawers", "cupboard", "microwave"]


## Whether the fridge or another tall part of a row of counters that starts at `from` is
## before a window.
func _tall_hides_window(row: Array, ahead: Vector2, from: float) -> bool:
	for part: String in row:
		var wide: float = FurnitureRules.COUNTERS[part][0]
		if part in FurnitureRules.TALL_PARTS and _hides_window(_box(_at_wall(ahead, from), ahead, Vector2(0.0, -FurnitureRules.COUNTER_DEPTH), Vector2(wide, 0.0))):
			return true
		from += wide
	return false


func _counter(part: String, ahead: Vector2, slide: float) -> Array:
	var at := _at_wall(ahead, slide) + ahead * FurnitureRules.COUNTER_DEPTH / 2.0
	var half := Vector2(FurnitureRules.COUNTERS[part][0], FurnitureRules.COUNTER_DEPTH) / 2.0
	var made: Array = FurnitureRules.COUNTERS[part][1]
	if _hides_window(_box(at, ahead, -half, half)):
		# Nothing hangs in front of the glass.
		made = made.filter(func(piece: Array) -> bool: return not piece[0] in FurnitureRules.HANGING)
	return made.map(func(piece: Array) -> Dictionary: return _piece(piece[0], at, ahead, Vector2.ZERO, 0.0, _tints[piece[1]]))


## A kitchen island with stools on one side, and room to walk all round it.
func _place_island(_type: String) -> Array:
	const DEEP := 0.98
	const STOOL := 0.42
	for island: Array in FurnitureRules.ISLANDS:
		var half := Vector2(island[0] / 2.0, (DEEP + STOOL) / 2.0)
		for ahead: Vector2 in _ways_round():
			for off: Vector2 in OFFSETS:
				var at := _in_middle(ahead, half, off)
				if not at.is_finite() or not _put([_box(at, ahead, -half, half)] as Array[Rect2]):
					continue
				var top := at - ahead * STOOL / 2.0
				var long := "Long" if island[0] > 2.0 else "Short"
				var pieces := [_piece("Island" + long, top, ahead, Vector2.ZERO, 0.0, _tints.cabinet), _piece("IslandTop" + long, top, ahead, Vector2.ZERO, 0.0, _tints.worktop)]
				pieces.append_array(_under_island(top, ahead, island[1], _rng.randi_range(0, 1), _tints.cabinet))
				for i: int in island[1]:
					pieces.append(_piece("Stool", top, ahead, Vector2((i - (island[1] - 1) / 2.0) * 0.64, -DEEP / 2.0 - 0.18), _rng.randf_range(-0.3, 0.3), _wood))
				return pieces
	return []


## The counters an island is made of, `count` in a row, with their backs to the stools.
## Every other one has drawers, and the rest doors, starting with either.
static func _under_island(spot: Vector2, ahead: Vector2, count: int, first: int, tint: Color) -> Array:
	var pieces := []
	for i in count:
		var kind: String = FurnitureRules.UNDER_ISLAND.keys()[(i + first) % 2]
		for part: Array in [["CounterCase", "cabinet"]] + FurnitureRules.UNDER_ISLAND[kind]:
			pieces.append(_piece(part[0], spot, ahead, Vector2((i - (count - 1) / 2.0) * 0.7, 0.16), PI, tint))
	return pieces


## Places to try for something in the middle, as shares of the spare room each way.
const OFFSETS := [Vector2.ZERO, Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]


## The four ways something in the middle can face, those along the room first.
func _ways_round() -> Array[Vector2]:
	var along := Vector2.UP if _inner.size.x >= _inner.size.y else Vector2.RIGHT
	if _rng.randf() < 0.5:
		along = -along
	return [along, -along, along.orthogonal(), -along.orthogonal()]


## A place for something in the middle that people can walk all round, `off` the
## middle of the floor that is left. INF when there is none.
func _in_middle(ahead: Vector2, half: Vector2, off: Vector2) -> Vector2:
	var left := _inner
	# What stands along a wall makes the open floor smaller.
	for solid in _solids:
		for axis in 2:
			if solid.size[1 - axis] < 1.2:
				continue
			var low := left.position
			var high := left.end
			if absf(solid.position[axis] - _inner.position[axis]) < 0.05:
				low[axis] = maxf(low[axis], solid.end[axis])
			elif absf(solid.end[axis] - _inner.end[axis]) < 0.05:
				high[axis] = minf(high[axis], solid.position[axis])
			if high[axis] - low[axis] > 1.0:
				left = Rect2(low, high - low)
	var upright := absf(ahead.y) > 0.5
	var spare := left.size / 2.0 - (half if upright else Vector2(half.y, half.x)) - Vector2.ONE * LANE
	if spare.x < 0.0 or spare.y < 0.0:
		return Vector2.INF
	var at := left.get_center() + off * spare * 0.8
	var around := _box(at, ahead, -half, half).grow(LANE - 0.02)
	return Vector2.INF if _solids.any(func(solid: Rect2) -> bool: return solid.intersects(around)) else at


## A table in the middle of the room, along it, with chairs all round. In a
## kitchen it is a small one.
func _place_table(type: String) -> Array:
	var chair := "ChairSlats" if _rng.randf() < 0.5 else "ChairPanel"
	var tables: Array = FurnitureRules.TABLES if type in ["dining", "meeting"] else FurnitureRules.TABLES.slice(2)
	if _rng.randf() < FurnitureRules.ROUND[type]:
		tables = [FurnitureRules.ROUND_TABLE] + tables
	var stools := _rng.randf() < FurnitureRules.ROUND_WITH_STOOLS
	for table: Array in tables:
		var ahead := _ways_round()[0]
		var half := Vector2(table[1] / 2.0 + (0.42 if table[4] else 0.0), table[2] / 2.0 + (0.42 if table[3] else 0.0))
		var spare := _reach(ahead) / 2.0 - half
		if minf(spare.x, spare.y) < (LANE if table[1] > 1.5 else 0.0):
			continue
		var places := []
		if type == "kitchen":
			places = OFFSETS.map(func(off: Vector2) -> Vector2: return _in_middle(ahead, half, off))
		# In a tight room, people may have to squeeze past.
		places.append_array(OFFSETS.map(func(off: Vector2) -> Vector2: return _inner.get_center() + (off * spare * 0.8).rotated(ahead.angle() + PI / 2.0)))
		for at: Vector2 in places:
			if not at.is_finite() or not _put([_box(at, ahead, -half, half)] as Array[Rect2]):
				continue
			var pieces := [_piece(table[0], at, ahead, Vector2.ZERO, 0.0, _wood)]
			if type == "dining" and _rng.randf() < FurnitureRules.FLOWERS:
				pieces.append(_piece("VaseTable", at, ahead, Vector2.ZERO, 0.0, _tint("vase")))
				pieces.append(_piece("VaseFlowers", at, ahead, Vector2.ZERO))
			var seat := "StoolWood" if stools and table == FurnitureRules.ROUND_TABLE else chair
			for side: float in [-1.0, 1.0]:
				var turn := 0.0 if side > 0.0 else PI
				for i: int in table[3]:
					var x: float = (i - (table[3] - 1) / 2.0) * table[1] / table[3] * 0.95
					pieces.append(_piece(seat, at, ahead, Vector2(x, side * (table[2] / 2.0 + _pulled_out())), turn + _rng.randf_range(-0.12, 0.12), _wood))
				if table[4]:
					pieces.append(_piece(seat, at, ahead, Vector2(side * (table[1] / 2.0 + _pulled_out()), 0.0), (PI / 2.0 if side > 0.0 else -PI / 2.0) + _rng.randf_range(-0.12, 0.12), _wood))
			return pieces
	return []


func _pulled_out() -> float:
	return _rng.randf_range(0.02, 0.14)


## How far a couch out in the room may be from the screen, the best first. 0 stands it
## against the wall across from it.
const GAPS := [0.0, 2.8, 2.1, 1.5]
const LEAST_GAP := 1.25
const MOST_GAP := 3.6


## From the screen's stand to the couch in a room this deep, or 0 when it cannot be there.
static func _couch_gap(deep: float, off_wall: float) -> float:
	var most := deep - TV_DEPTH - COUCH_DEPTH
	if off_wall == 0.0:
		return most if most >= LEAST_GAP and most <= MOST_GAP else 0.0
	# With room to walk behind it.
	return off_wall if most - off_wall >= LANE else 0.0


## From the middle of a counter to what is behind it, with room for whoever sells there.
const COUNTER := Vector2(1.84, 0.64)
const BEHIND_COUNTER := 0.8
## Racks in a shop stand back to back, with this much to walk in between the rows.
const RACK := Vector2(1.2, 0.42)
const AISLE := 1.35
const WIDEST_AISLE := 3.6
const WAREHOUSE_AISLE := 2.2


## A counter with a register, off to one side of the front door. People come in facing it
## from the front, and whoever sells stands with their back to a wall.
func _place_sales_counter(_type: String) -> Array:
	var door := _entries[0] if not _entries.is_empty() else _inner.get_center()
	var half := COUNTER / 2.0
	var best := []
	for spot: Array in _wall_spots(COUNTER.x, func(_slide: float) -> float: return 0.0, SLIDES):
		var ahead: Vector2 = spot[0]
		var at := _at_wall(ahead, spot[1]) + ahead * (BEHIND_COUNTER + half.y)
		# Near the door, but not right in front of it.
		best.append([absf(at.distance_to(door) - 2.6) + spot[2] * 0.3, ahead, at])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for spot: Array in best.slice(0, 24):
		if _put([_box(spot[2], spot[1], -half, half)] as Array[Rect2]):
			_clear.append(_box(spot[2], spot[1], Vector2(-half.x, half.y), Vector2(half.x, half.y + BEHIND_COUNTER)))
			return [_piece("SalesCounter", spot[2], spot[1], Vector2.ZERO, 0.0, _wood), _piece("Register", spot[2], spot[1], Vector2.ZERO)]
	return []


## Rows of racks back to back, which run away from the front door. Like pews they are far
## enough apart to walk between, so _can_walk() is not asked.
func _place_aisles(_type: String) -> Array:
	var ahead := _way_in if _way_in != Vector2.ZERO else _ways_round()[0]
	ahead = Vector2(signf(ahead.x), 0.0) if absf(ahead.x) > absf(ahead.y) else Vector2(0.0, signf(ahead.y))
	var reach := _reach(ahead)
	var deep := RACK.y * 2.0
	# Racks along the walls get room too.
	var side := RACK.y + AISLE
	var rows := floori((reach.x - side * 2.0 + AISLE) / (deep + AISLE))
	var each := floori((reach.y - RACK.y - AISLE - LANE * 1.6) / RACK.x)
	if rows < 1 or each < 1:
		return []
	# Long rows are broken by a way across.
	var blocks := ceili(float(each) / FurnitureRules.AISLE_LONGEST)
	if blocks > 1:
		each = floori((reach.y - RACK.y - AISLE - LANE * 1.6 - AISLE * (blocks - 1)) / RACK.x)
	var long := mini(floori(float(each) / blocks), FurnitureRules.AISLE_LONGEST)
	# A shop too big to fill has fewer rows, further apart, and those nearest the door first.
	var apart := deep + AISLE
	var most := maxi(floori(FurnitureRules.AISLE_RACKS / (long * 2.0)), 1)
	if rows > most:
		apart = minf(rows * apart / most, WIDEST_AISLE + deep)
		rows = most
	var tint: Color = _tints.metal
	var pieces := []
	var racks := 0
	for block in blocks:
		for row in rows:
			var across := (row - (rows - 1) / 2.0) * apart
			for count in range(long, 0, -1):
				if racks + count * 2 > FurnitureRules.AISLE_RACKS:
					continue
				var from := LANE * 1.6 + block * (long * RACK.x + AISLE)
				# Shorter where the counter or a doorway is in the way, at the end near the door.
				var middle := _at_wall(ahead, across) + ahead * (from + (long - count / 2.0) * RACK.x)
				var half := Vector2(RACK.y, count * RACK.x / 2.0)
				var solid := _box(middle, ahead, -half, half)
				if not _fits(solid) or not _has_room_around(solid) or _solids.any(func(other: Rect2) -> bool: return other.intersects(solid.grow(LANE - 0.02))):
					continue
				_solids.append(solid)
				racks += count * 2
				for i in count:
					var at := middle + ahead * (i - (count - 1) / 2.0) * RACK.x
					for facing: Vector2 in [ahead.orthogonal(), -ahead.orthogonal()]:
						pieces.append(_piece("StoreShelf", at + facing * RACK.y / 2.0, facing, Vector2.ZERO, 0.0, tint))
						if _rng.randf() < 0.75:
							pieces.append(_piece("Goods" + ["A", "B", "C"][_rng.randi_range(0, 2)], at + facing * RACK.y / 2.0, facing, Vector2.ZERO))
				break
	return pieces


## Rows of racks and of crates in the hall of a warehouse, wide enough apart for carts. A big
## hall gets them all over, with gaps, rather than many near the door.
func _place_warehouse_rows(_type: String) -> Array:
	var ahead := _way_in if _way_in != Vector2.ZERO else _ways_round()[0]
	ahead = Vector2(signf(ahead.x), 0.0) if absf(ahead.x) > absf(ahead.y) else Vector2(0.0, signf(ahead.y))
	var reach := _reach(ahead)
	if reach.x * reach.y < FurnitureRules.WAREHOUSE_AREA:
		return []
	const METAL_RACK := Vector2(1.36, 0.47)
	const CRATE := Vector2(1.08, 0.76)
	const LONG := 4
	var block := Vector2(CRATE.y * 2.0, LONG * METAL_RACK.x)
	var margin := METAL_RACK.y + LANE * 1.6
	var rows := floori((reach.x - margin * 2.0 + WAREHOUSE_AISLE) / (block.x + WAREHOUSE_AISLE))
	var blocks := floori((reach.y - margin * 2.0 + WAREHOUSE_AISLE) / (block.y + WAREHOUSE_AISLE))
	if rows < 1 or blocks < 1:
		return []
	var cells: Array[Vector2i] = []
	for row in rows:
		for n in blocks:
			cells.append(Vector2i(row, n))
	# The random numbers of the room, so that a seed gives the same hall every time.
	for i in range(cells.size() - 1, 0, -1):
		var other := _rng.randi_range(0, i)
		var kept := cells[i]
		cells[i] = cells[other]
		cells[other] = kept
	var pieces := []
	var racks := 0
	var spare := Vector2(reach.x - margin * 2.0 - rows * block.x, reach.y - margin * 2.0 - blocks * block.y) / Vector2(maxi(rows - 1, 1), maxi(blocks - 1, 1))
	for cell in cells:
		if racks + LONG * 2 > FurnitureRules.WAREHOUSE_RACKS:
			break
		var middle := _at_wall(ahead, (cell.x - (rows - 1) / 2.0) * (block.x + minf(spare.x, WAREHOUSE_AISLE * 2.0))) \
				+ ahead * (margin + block.y / 2.0 + cell.y * (block.y + minf(spare.y, WAREHOUSE_AISLE * 2.0)))
		var crates := _rng.randf() < FurnitureRules.WAREHOUSE_CRATES
		var size := CRATE if crates else METAL_RACK
		var solid := _box(middle, ahead, -Vector2(size.y, LONG * size.x / 2.0), Vector2(size.y, LONG * size.x / 2.0))
		if not _fits(solid) or not _has_room_around(solid) or _solids.any(func(other: Rect2) -> bool: return other.intersects(solid.grow(LANE - 0.02))):
			continue
		_solids.append(solid)
		racks += LONG * 2
		for i in LONG:
			for facing: Vector2 in [ahead.orthogonal(), -ahead.orthogonal()]:
				var at := middle + ahead * (i - (LONG - 1) / 2.0) * size.x + facing * size.y / 2.0
				if not crates:
					pieces.append(_piece("RackLong", at, facing, Vector2.ZERO))
					if _rng.randf() < 0.8:
						pieces.append(_piece("RackThings" + ["A", "B"][_rng.randi_range(0, 1)], at, facing, Vector2.ZERO))
				else:
					for part: String in ["Crate", "CrateLid", "CrateStraw"]:
						pieces.append(_piece(part, at, facing, Vector2.ZERO))
	return pieces


## How far the lectern stands from the wall behind it, and the first pew. The rows are
## far enough apart for people, and zombies, to walk between them.
const LECTERN_GAP := 1.6
const PEWS_FROM := 4.0
## Kept free behind the last row, which leaves room for steps inside the front door.
const PEWS_BEHIND := 1.4
const PEW_PITCH := PEW_DEPTH + 1.1
const CHURCH_AISLE := 1.8
## Where the cross may hang, as shares of half the wall.
const CROSS_SLIDES := [0.0, -0.1, 0.1, -0.2, 0.2, -0.3, 0.3, -0.4, 0.4, -0.55, 0.55]


## The main room of a church: a cross on the wall across from the front door, a lectern
## before it, and rows of pews facing them, with aisles between and around.
func _place_pews(_type: String) -> Array:
	var ways := []
	for quarter in 4:
		var ahead := Vector2.UP.rotated(quarter * PI / 2.0).round()
		var rows := floori((_reach(ahead).y - PEWS_FROM - PEWS_BEHIND) / PEW_PITCH)
		var slide := _cross_slide(ahead)
		# People rather come in behind the pews than beside the lectern.
		var cost := (1.0 - ahead.dot(_way_in)) * 1.5 + maxi(0, 4 - rows) * 0.8 + (0.0 if is_finite(slide) else 2.0)
		ways.append([cost + _rng.randf() * 0.1, ahead, slide])
	ways.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var cushions := _rng.randf() < FurnitureRules.PEW_CUSHIONS
	var wood := _any(FurnitureRules.PEW_WOODS)
	for way: Array in ways:
		var ahead: Vector2 = way[1]
		var hung := is_finite(way[2])
		var slide: float = way[2] if hung else 0.0
		var stand := _place_lectern(ahead, slide, wood)
		if stand.is_empty():
			continue
		var rows := _pew_rows(ahead, cushions, wood)
		if rows.is_empty() and way != ways[-1]:
			_solids.pop_back()
			continue
		if hung:
			stand.append(_piece("Cross", _at_wall(-ahead, slide) + ahead * (WALL_GAP - CROSS_OFF), -ahead, Vector2.ZERO, 0.0, wood))
		return stand + rows
	return []


## How far along the wall ahead the cross hangs, as near its middle as doors and windows
## let it, or INF.
func _cross_slide(ahead: Vector2) -> float:
	var room := Transform2D(_turn, Vector2.ZERO).scaled(Vector2.ONE * SIZE) * _shape
	var out := -ahead.rotated(_turn)
	for share: float in CROSS_SLIDES:
		var slide := share * _reach(ahead).x / 2.0
		var middle := _at_wall(-ahead, slide) + ahead * WALL_GAP
		if [-0.44, -0.22, 0.0, 0.22, 0.44].all(func(off: float) -> bool:
				var spot := (middle + ahead.orthogonal() * off).rotated(_turn) * SIZE
				var behind: Array = _walls[_level].filter(func(wall: Dictionary) -> bool: return Geometry2D.get_closest_point_to_segment(spot, wall.a, wall.b).distance_to(spot) < 0.05)
				return not behind.is_empty() and behind.all(func(wall: Dictionary) -> bool: return _wall_is_free(wall, spot, out, room))):
			return slide
	return INF


## The lectern before the wall ahead, with room for the pastor behind it.
func _place_lectern(ahead: Vector2, slide: float, wood: Color) -> Array:
	const HALF := Vector2(0.38, 0.3)
	for off: float in [0.0, -1.0, 1.0, -2.0, 2.0]:
		for gap: float in [LECTERN_GAP, LECTERN_GAP + 0.5, LANE + HALF.y]:
			var at := _at_wall(-ahead, slide + off) - ahead * gap
			if _put([_box(at, -ahead, -HALF, HALF)] as Array[Rect2]):
				return [_piece("Lectern", at, -ahead, Vector2.ZERO, 0.0, wood), _piece("LecternThings", at, -ahead, Vector2.ZERO)]
	return []


## Rows of pews facing `ahead`. Everything between them is wide enough to walk through, so
## _can_walk(), too coarse for this in a big hall, is not asked.
func _pew_rows(ahead: Vector2, cushions: bool, wood: Color) -> Array:
	var reach := _reach(ahead)
	var wide := reach.x - LANE * 2.0
	# An even number of blocks leaves an aisle down the middle.
	var blocks := 1
	for more: int in [2, 4]:
		var each := _pew_seats((wide - CHURCH_AISLE * (more - 1)) / more)
		if more <= FurnitureRules.PEW_BLOCKS and each >= 2 and (blocks == 1 or _pew_seats((wide - CHURCH_AISLE) / 2.0) > FurnitureRules.PEW_LONGEST + 1):
			blocks = more
	var most := mini(_pew_seats((wide - CHURCH_AISLE * (blocks - 1)) / blocks), FurnitureRules.PEW_LONGEST)
	var long := most * PEW_SEAT + PEW_END * 2.0
	var rows := mini(floori((reach.y - PEWS_FROM - PEW_DEPTH - PEWS_BEHIND) / PEW_PITCH) + 1, FurnitureRules.PEW_ROWS)
	var pieces := []
	for row in rows:
		for block in blocks:
			var middle := (block - (blocks - 1) / 2.0) * (long + CHURCH_AISLE)
			# Shorter beside a doorway, at the end where it is in the way.
			var placed := false
			for seats in range(most, 0, -1):
				for end: float in [-1.0, 1.0] if seats < most else [0.0]:
					var at := _at_wall(-ahead, -(middle + end * (most - seats) * PEW_SEAT / 2.0)) - ahead * (PEWS_FROM + PEW_DEPTH / 2.0 + row * PEW_PITCH)
					var half := Vector2(seats * PEW_SEAT / 2.0 + PEW_END, PEW_DEPTH / 2.0)
					var solid := _box(at, ahead, -half, half)
					if placed or not _fits(solid) or not _has_room_around(solid):
						continue
					placed = true
					_solids.append(solid)
					var books := range(seats).map(func(_i: int) -> bool: return _rng.randf() < FurnitureRules.PEW_BOOKS)
					pieces.append_array(_pew(at, ahead, books, cushions, wood, _tints.cloth))
	return pieces


static func _pew_seats(room: float) -> int:
	return floori((room - PEW_END * 2.0) / PEW_SEAT)


## True when people can walk all round it without leaving this part of the room.
func _has_room_around(solid: Rect2) -> bool:
	var around := solid.grow(LANE - 0.02)
	return [around.position, around.end, Vector2(around.position.x, around.end.y), Vector2(around.end.x, around.position.y)].all(
			func(corner: Vector2) -> bool: return Geometry2D.is_point_in_polygon(corner, _shape))


## A pew put together from its parts, with a stretch for each of `books`, which says
## whether there are hymn books behind it.
static func _pew(spot: Vector2, ahead: Vector2, books: Array, cushions: bool, wood: Color, cloth: Color) -> Array:
	var long := books.size() * PEW_SEAT + PEW_END * 2.0
	var pieces := [_piece("PewEnd", spot, ahead, Vector2(-long / 2.0, 0), 0.0, wood), _piece("PewEnd", spot, ahead, Vector2(long / 2.0 - PEW_END, 0), 0.0, wood)]
	for i in books.size():
		var from := Vector2(-long / 2.0 + PEW_END + PEW_SEAT * i, 0)
		pieces.append(_piece("PewSeat", spot, ahead, from, 0.0, wood))
		if cushions:
			pieces.append(_piece("PewCushion", spot, ahead, from, 0.0, cloth))
		if books[i]:
			pieces.append(_piece("PewBooks", spot, ahead, from))
	return pieces


## A TV against a wall and a couch facing it: against the wall across from it, or
## out in the room when that is too far. Big rooms get a corner couch or an
## armchair too.
func _place_couch_and_tv(_type: String) -> Array:
	var look := { "style": _rng.randi_range(0, 2), "tint": _cloth() }
	var extra: String = ["corner", "armchair", ""][_rng.randi_range(0, 2)]
	var spots := _wall_spots(2.0, func(slide: float) -> float: return absf(slide) * 1.5, SLIDES)
	# Every way with a bigger couch, before a smaller one.
	var ways := []
	for seats: int in [4, 3, 2]:
		for more: String in [extra, ""] if not extra.is_empty() else [""]:
			for off_wall: float in GAPS:
				ways.append([seats, more, off_wall])
	for way: Array in ways:
		var seats: int = way[0]
		var more: String = way[1]
		var off_wall: float = way[2]
		var long := seats * SEAT + ARM * 2.0
		for spot: Array in spots:
			var ahead: Vector2 = spot[0]
			var reach := _reach(ahead)
			var wide := long + (0.95 - ARM if more == "corner" else 1.6 if more == "armchair" else 0.0)
			# The couch takes at most two thirds of the room, or it looks crammed in.
			if long > reach.x * 0.68 or wide > reach.x:
				continue
			var gap := _couch_gap(reach.y, off_wall)
			if gap <= 0.0:
				continue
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
				# Nothing goes in front of the screen.
				_clear.append(_box(screen, ahead, Vector2(-0.8, -TV_DEPTH - gap), Vector2(0.8, -TV_DEPTH - 0.02)))
				# In front of the couch, with its front feet on it.
				# A corner couch has its long end in the way at one side.
				for side: float in [-hand, hand] if more != "corner" else [-hand]:
					_couch_ends.append([couch + ahead.orthogonal() * side * (long / 2.0 + 0.3), -ahead])
				_table_spot = [couch - ahead * (COUCH_DEPTH / 2.0 + 0.62), ahead, _clear[-1]]
				_rug_spots.append([screen + ahead * (TV_DEPTH + gap / 2.0 + 0.2), ahead, _solids.duplicate()])
				pieces.append(_piece("TvBig" if big else "TvSmall", screen, ahead, Vector2(0, -TV_DEPTH / 2.0), 0.0, _wood))
				return pieces
	# No room for both, so just somewhere to sit.
	for spot: Array in _wall_spots(SEAT * 2.0 + ARM * 2.0, func(slide: float) -> float: return absf(slide)):
		var made := _couch(_at_wall(spot[0], spot[1]) + spot[0] * COUCH_DEPTH / 2.0, spot[0], 2, look, 0.0)
		if _put(made.solids):
			return made.pieces
	return []


## A coffee table in front of the couch, within reach of those on it.
func _place_coffee_table(_type: String) -> Array:
	const HALF := Vector2(0.5, 0.28)
	if _table_spot.is_empty():
		return []
	var at: Vector2 = _table_spot[0]
	var ahead: Vector2 = _table_spot[1]
	var table := _box(at, ahead, -HALF, HALF)
	# It is low enough to stand in front of the screen.
	var before := _clear.duplicate()
	_clear.erase(_table_spot[2])
	var stands := _put([table] as Array[Rect2])
	_clear = before
	if not stands:
		return []
	for spot in _rug_spots:
		spot[2].append(table)
	var pieces := [_piece("CoffeeTable", at, ahead, Vector2.ZERO, 0.0, _wood)]
	if _rng.randf() < 0.7:
		pieces.append(_piece("CoffeeTableThings", at, ahead, Vector2.ZERO, PI if _rng.randf() < 0.5 else 0.0))
	return pieces


## A small table with a lamp at the end of the couch, or else against a wall.
func _place_lamp_table(_type: String) -> Array:
	const HALF := Vector2(0.25, 0.25)
	for end in _couch_ends:
		if _put([_box(end[0], end[1], -HALF, HALF)] as Array[Rect2]):
			return FurnitureRules.ITEMS["lamp table"].kinds[0].pieces.map(func(part: Array) -> Dictionary: return _piece(part[0], end[0], end[1], Vector2.ZERO, 0.0, _tint(part[1])))
	return _place_together(["lamp table"])


## Puts a light switch beside a doorway of a room, on the wall inside it: rather
## where the camera sees it, and by the way in rather than a door to a closet.
func _place_switch(level: int, room: Dictionary) -> void:
	var inside := func(spot: Vector2) -> bool: return room.parts.any(func(part: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(spot, part))
	var around := Rect2(room.parts[0][0], Vector2.ZERO)
	for part: PackedVector2Array in room.parts:
		around = around.merge(WorldMap._bounds_of(part))
	around = around.grow(0.5)
	var best := {}
	var most := -INF
	for wall: Dictionary in _walls[level]:
		if not wall.door or wall.has("garage") or not around.has_point(wall.door_at):
			continue
		var along: Vector2 = (wall.b - wall.a).normalized()
		var pieces := MapChunk.wall_pieces(wall)
		if pieces.size() < 3:
			continue # too short for its doorway
		for out: Vector2 in [along.orthogonal(), -along.orthogonal()]:
			if not inside.call(wall.door_at + out * 0.3):
				continue
			var from: String = _plan.room_at(wall.door_at - out * 0.5, level).get("type", "")
			var worth := (2.0 if out.y > 0.5 else 0.0) + (1.0 if from in ["", "hall", "foyer", "entry"] else -3.0 if from in HouseRules.DEAD_ENDS else 0.0)
			if worth <= most:
				continue
			for piece in pieces.slice(0, 2):
				var away := -along if piece.has("first") else along
				var spot: Vector2 = (piece.b if piece.has("first") else piece.a) + away * 0.3
				# Its whole width has to be on this wall, clear of the corner.
				if piece.a.distance_to(piece.b) > 0.6 and inside.call(spot + away * 0.25 + out * 0.2) and not _hides_switch(level, spot, out):
					most = worth
					best = { "at": spot + out * PAINTING_OFF, "turn": -PI / 2.0 - out.angle() }
					break
	if not best.is_empty():
		levels[level].switches.append(best)


## True when a window or something tall is where a switch would go.
func _hides_switch(level: int, spot: Vector2, out: Vector2) -> bool:
	for window: Dictionary in _windows[level]:
		if Geometry2D.get_closest_point_to_segment(spot, window.a, window.b).distance_to(spot) < 0.25:
			return true
	for piece: Dictionary in levels[level].pieces:
		if piece.kind in FurnitureRules.TALL or piece.kind in FurnitureRules.HIDES_SWITCH:
			var off: Vector2 = piece.at - spot
			if absf(off.dot(out)) < 1.2 and absf(off.cross(out)) < 0.75:
				return true
	return false


## A painting in the middle of a free stretch of wall, only on walls that face the
## camera, as nobody would ever see the others.
func _place_painting(_type: String) -> Array:
	var kinds := FurnitureRules.PAINTINGS.keys()
	var kind: String = kinds[_rng.randi_range(0, kinds.size() - 1)]
	var half: float = FurnitureRules.PAINTINGS[kind].size.x / FurnitureRules.RUG_PIXELS / 2.0 * SIZE
	var room := Transform2D(_turn, Vector2.ZERO).scaled(Vector2.ONE * SIZE) * _shape
	var best := {}
	var most := 0.0
	for wall: Dictionary in _walls[_level]:
		var length: float = wall.a.distance_to(wall.b)
		if length < half * 2.0 + 0.4:
			continue
		var along: Vector2 = (wall.b - wall.a) / length
		for out: Vector2 in [along.orthogonal(), -along.orthogonal()]:
			# The camera is to the south, looking north and down.
			if out.y < 0.5:
				continue
			const STEP := 0.2
			var from := INF
			for i in ceili(length / STEP) + 1:
				var spot: Vector2 = wall.a + along * i * STEP
				var free := i * STEP < length and _wall_is_free(wall, spot, out, room)
				if free and from == INF:
					from = i * STEP
				elif not free and from != INF:
					var long := (i - 1) * STEP - from
					# Rather on an inner wall, where no window can be.
					var worth := long * out.y * _rng.randf_range(0.6, 1.0) * (0.3 if wall.has("miters") else 1.0)
					if long >= half * 2.0 + 0.2 and worth > most:
						most = worth
						best = { "kind": kind, "at": wall.a + along * (from + long / 2.0) + out * PAINTING_OFF, "turn": -PI / 2.0 - out.angle() }
					from = INF
	if not best.is_empty():
		_paintings.append(best)
	return []


## True when nothing covers this spot of a wall, seen from the `room` on its `out` side.
func _wall_is_free(wall: Dictionary, spot: Vector2, out: Vector2, room: PackedVector2Array) -> bool:
	if not Geometry2D.is_point_in_polygon(spot + out * 0.3, room):
		return false
	if wall.door and spot.distance_to(wall.door_at) < wall.get("door_width", WorldMap.DOOR_WIDTH) / 2.0 + 0.5: # with room for a light switch
		return false
	for other in _paintings:
		if other.at.distance_to(spot) < 1.0:
			return false
	for window: Dictionary in _windows[_level]:
		if Geometry2D.get_closest_point_to_segment(spot, window.a, window.b).distance_to(spot) < 0.2:
			return false
	for piece: Dictionary in _pieces:
		if piece.kind in FurnitureRules.TALL:
			var off: Vector2 = piece.at.rotated(_turn) * SIZE - spot
			if absf(off.dot(out)) < 1.2 and absf(off.cross(out)) < 0.85:
				return false
	return true


## A rug where the bed or the couch wants one, or else on open floor. It lies flat,
## so people walk over it and nothing has to make way.
func _place_rug(_type: String) -> Array:
	var kinds := FurnitureRules.RUGS.keys()
	var first := _rng.randi_range(0, kinds.size() - 1)
	for spot: Array in _rug_spots + [[_inner.get_center(), _ways_round()[0], []]]:
		for i in kinds.size():
			var kind: String = kinds[(first + i) % kinds.size()]
			var half: Vector2 = FurnitureRules.RUGS[kind].size / FurnitureRules.RUG_PIXELS / 2.0
			var lies := _box(spot[0], spot[1], -half, half)
			# Moved off the walls if it can stay near its place.
			var moved := lies.position.clamp(_inner.position, (_inner.end - lies.size).max(_inner.position))
			if moved.distance_to(lies.position) > 0.7:
				continue
			lies.position = moved
			if _rug_fits(lies, spot[2]):
				_rugs.append({ "kind": kind, "at": lies.get_center(), "turn": -PI / 2.0 - spot[1].angle() })
				return []
	return []


## True when a rug lies within the room, with only `on_it` standing on it.
func _rug_fits(lies: Rect2, on_it: Array) -> bool:
	if not _inner.grow(0.01).encloses(lies):
		return false
	for corner: Vector2 in [lies.position, lies.end, Vector2(lies.position.x, lies.end.y), Vector2(lies.end.x, lies.position.y)]:
		if not Geometry2D.is_point_in_polygon(corner, _shape):
			return false
	return not _solids.any(func(solid: Rect2) -> bool: return solid.intersects(lies) and not on_it.has(solid))


## A couch put together from its parts. `corner` is 1 to turn it at its right
## end, -1 at its left, and 0 for a straight one. { "pieces", "solids" }
static func _couch(spot: Vector2, ahead: Vector2, seats: int, look: Dictionary, corner: float) -> Dictionary:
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


## What can be searched on one floor, once all rooms are done, as [{ "key", "kind", "at",
## "height" }]: see Containers. The drawers and doors of something stand in the same spot
## as it does, and so do the goods on a shelf.
func containers(level: int) -> Array[Dictionary]:
	if level >= levels.size():
		return []
	if _containers.has(level):
		return _containers[level]
	var made: Array[Dictionary] = []
	var of := {}
	# Spot, and whether it hangs over the counter there -> the container.
	var by_spot := {}
	var pieces: Array = levels[level].pieces
	for i in pieces.size():
		if LootRules.FURNITURE.has(pieces[i].kind):
			var about: Array = LootRules.FURNITURE[pieces[i].kind]
			var one := { "kind": about[0], "at": pieces[i].at, "height": about[1] * SIZE }
			by_spot[_spot_of(pieces[i])] = one
			made.append(one)
	for i in pieces.size():
		var one: Variant = by_spot.get(_spot_of(pieces[i]))
		if one and FurnitureRules.lootable(pieces[i].kind):
			of[i] = one
			if pieces[i].kind == LootRules.ONLY_DRAWERS:
				one.kind = "drawers"
	for one in made:
		# One hanging over another in the same spot is told apart by the height.
		one.key = Containers.key_of(one.kind + str(roundi(one.height)), one.at, level)
	_containers[level] = made
	_container_of[level] = of
	return made


static func _spot_of(piece: Dictionary) -> Array:
	return [piece.at.snapped(Vector2.ONE * 0.01), piece.kind.begins_with("Wall")]


## One floor's furniture as one mesh, or null when there is none. `searched` is
## WorldMap.searched: those drawers and doors stand open. What can be looted in this run and
## is not empty is highlighted.
func mesh_of(level: int, searched := {}, run_seed := 0) -> ArrayMesh:
	var builder := MeshBuilder.new()
	if level >= levels.size():
		return null
	var height := level * HousePlan.FLOOR_HEIGHT + 0.03
	var highlighted := {}
	for one in containers(level):
		highlighted[one.key] = Containers.is_highlighted(one.key, searched, run_seed)
	for i in levels[level].pieces.size():
		var piece: Dictionary = levels[level].pieces[i]
		var part := _part(piece.kind)
		var turn := Basis(Vector3.UP, piece.turn)
		var place := Transform3D(turn * SIZE, Vector3(piece.at.x, height, piece.at.y))
		var container: Variant = _container_of[level].get(i)
		var is_searched: bool = container != null and searched.has(container.key)
		if is_searched and FurnitureRules.OPENS.has(piece.kind):
			var ajar := FurnitureRules.opened(piece.kind, lerpf(LootRules.AJAR.x, LootRules.AJAR.y, hash([container.key, piece.kind]) % 100 / 99.0))
			place *= ajar
			turn *= ajar.basis
		builder.vertices.append_array(place * part[0])
		builder.normals.append_array(Transform3D(turn, Vector3.ZERO) * part[1])
		builder.uvs.append_array(part[2])
		builder.colors.append_array(_tinted(piece.kind, piece.tint))
		if part.size() > 3 and container != null and highlighted[container.key]:
			builder.uv2s.append_array(part[3])
		else:
			builder.uv2s.resize(builder.vertices.size())
	return builder.commit()


## One floor's rugs, paintings and light switches, all flat pictures, or null when there are none.
func rugs_of(level: int) -> ArrayMesh:
	var builder := MeshBuilder.new()
	if level >= levels.size():
		return null
	var foot := level * HousePlan.FLOOR_HEIGHT
	for rug: Dictionary in levels[level].rugs:
		_add_picture(builder, rug, FurnitureRules.RUGS[rug.kind], foot + RUG_HEIGHT, Basis.IDENTITY)
	for painting: Dictionary in levels[level].paintings:
		_add_picture(builder, painting, FurnitureRules.PAINTINGS[painting.kind], foot + FurnitureRules.PAINTING_HEIGHT * SIZE, HUNG)
	for switch: Dictionary in levels[level].switches:
		_add_picture(builder, switch, FurnitureRules.SWITCH, foot + FurnitureRules.SWITCH_HEIGHT * SIZE, HUNG)
	return builder.commit()


## Adds one part of the picture. `tilt` turns it from lying on the floor, seen from
## above, to how it hangs.
static func _add_picture(builder: MeshBuilder, picture: Dictionary, part: Rect2, height: float, tilt: Basis) -> void:
	var place := Transform3D(Basis(Vector3.UP, picture.turn) * tilt, Vector3(picture.at.x, height, picture.at.y))
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		var off := (corner - Vector2.ONE / 2.0) * part.size / FurnitureRules.RUG_PIXELS * SIZE
		builder.vertices.append(place * Vector3(off.x, 0, off.y))
		builder.normals.append(place.basis.y)
		builder.uvs.append((part.position + corner * part.size) / RUG_PICTURE.get_size())
		builder.colors.append(Color.WHITE)
		builder.uv2s.append(Vector2.ZERO)


## The vertex colors of one piece: its tint, and in the alpha its marks if it can be looted.
## They are kept, as a shop has dozens of the same shelf and setting each alpha is slow.
static func _tinted(kind: String, tint: Color) -> PackedColorArray:
	var key := kind + tint.to_html(false)
	if not _colored.has(key):
		var part := _part(kind)
		var colors := PackedColorArray()
		colors.resize(part[0].size())
		# Shaders get vertex colours as they are, and light is reckoned in linear ones.
		colors.fill(tint.srgb_to_linear())
		if part.size() > 3:
			for i in colors.size():
				colors[i].a = part[4][i]
		_colored[key] = colors
	return _colored[key]


## Reads the model file, unless that is done. Town.warm_up() does it before play starts.
static func load_parts() -> void:
	if _parts.is_empty():
		_parts = StreetObjects.read_parts("res://map/houses/furniture.glb")
		for kind: String in _parts:
			if FurnitureRules.lootable(kind):
				_parts[kind].append_array(Loot.marks(_parts[kind], SIZE))


## [vertices, normals, uvs] of one piece, three to a triangle, and its marks if it can be looted.
static func _part(kind: String) -> Array:
	load_parts()
	return _parts[kind]
