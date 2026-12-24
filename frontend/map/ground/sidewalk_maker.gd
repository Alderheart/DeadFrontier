class_name SidewalkMaker
extends RefCounted
## Makes up the sidewalks the map lacks, a tile at a time. Mapped ones are never
## changed; these fill the gaps between them, so that every crosswalk leads
## somewhere. The rules, and what holds each one up:
##
## 1. A sidewalk starts at a crosswalk, and each end of a crosswalk gets a
##    paved way to one (_land).
## 2. It runs beside the street, with the same strip of grass as mapped
##    sidewalks, and turns the corner with it (_trace_streets).
## 3. It never enters a street (_outside_streets). Driveways and car park lanes
##    it may cross, but not lie along (_is_along_lane).
## 4. It keeps clear of buildings and fences. Where they are too close it gives
##    up the grass and squeezes past at the kerb, and if that is not enough it
##    stops (_find_room). It also stops at water.
## 5. Where the map has a sidewalk on that side, it joins it and ends (_grow).
## 6. It goes no further than REACH from a crosswalk, so crosswalks up to twice
##    that apart are connected (_grow).
## 7. It does not run out into empty land: past the last building it stops,
##    unless it is on its way to another crosswalk or sidewalk (_trim).
##
## Nothing here is random, so the same tile always gets the same sidewalks.

## Streets that get sidewalks. Others only stop them.
const WALKED := ["minor", "tertiary", "secondary", "primary"]
## All of these are world units.
const WIDTH := WorldMap.ROAD_WIDTHS.path * WorldMap.SCALE
## From the kerb to the middle of a sidewalk.
const INSET := WorldMap.VERGE * WorldMap.SCALE + WIDTH / 2.0
const REACH := 260.0
## Clear ground between a sidewalk's side and a wall, or a fence.
const WALL_GAP := 0.6
const FENCE_GAP := 0.3
## A mapped path this close, and going the same way, is this street's sidewalk.
const SAME_WALK := 18.0
## A sidewalk leads on past the last building for up to this far...
const LAST_HOUSE := 24.0
## ...and a crosswalk gets this much of one each way even with nothing around.
const LANDING := 20.0
## Ends shorter than this are left off.
const SHORT_TAIL := 14.0
## The most a crosswalk's end can be from the sidewalk it is joined to.
const LAND_REACH := 14.0
## Two loose ends this close are joined, as where a street changes width.
const LOOSE_ENDS := 9.0
## Sidewalks are worked out in steps this long.
const STEP := 5.0
const CELL := 32.0

enum Room { UNKNOWN, OPEN, BLOCKED }

## Results, as lines down the middle: the sidewalks, and the short ways that
## join them to crosswalks and to mapped sidewalks.
var walks: Array[PackedVector2Array] = []
var joins: Array[PackedVector2Array] = []

var _world: WorldMap
## Outlines of buildings that reach into the tile but belong to the next one.
var _edge_buildings: Array[PackedVector2Array] = []
var _inside: Rect2
## [a, b, half the street's width], and the numbers of those in each cell.
var _streets: Array[Array] = []
var _street_grid := {}
## The same for driveways, alleys and car park lanes.
var _lanes: Array[Array] = []
var _lane_grid := {}
## [a, b] of mapped sidewalks and paths, and the numbers of those in each cell.
var _mapped: Array[Array] = []
var _mapped_grid := {}
## Everywhere a sidewalk could go: points, and which are linked.
var _nodes := PackedVector2Array()
var _links: Array[PackedInt32Array] = []
var _node_grid := {}
var _room := PackedByteArray()
## Node -> how far along the sidewalks the nearest crosswalk is.
var _far := {}
## The links chosen: node -> nodes.
var _kept := {}
## Nodes a sidewalk may end at.
var _anchored := {}
var _budget: FrameBudget


## `streets` as WorldMap.add_tile() reads them, `mapped` the lines of paved
## paths and `crossings` as StreetObjects makes them.
func make(world: WorldMap, tile_rect: Rect2, streets: Array[Dictionary], mapped: Array[PackedVector2Array],
		crossings: Array[Dictionary], edge_buildings: Array[PackedVector2Array], budget: FrameBudget = null) -> void:
	if crossings.is_empty():
		return
	_world = world
	_inside = tile_rect
	_edge_buildings = edge_buildings
	_budget = budget
	for line in mapped:
		for i in range(1, line.size()):
			_file(_mapped_grid, _mapped.size(), line[i - 1], line[i])
			_mapped.append([line[i - 1], line[i]])
		if _budget:
			await _budget.check()
	await _trace_streets(streets, crossings)
	await _tie_loose_ends()
	var seeds := PackedInt32Array()
	for crossing in crossings:
		for side: float in [-1.0, 1.0]:
			_land(crossing, side, seeds)
		if _budget:
			await _budget.check()
	await _grow(seeds)
	await _trim()
	await _draw_lines()


# --- Where sidewalks could go ---

## Lays a line down each side of every street near a crosswalk, and round the
## outside of its bends.
func _trace_streets(streets: Array[Dictionary], crossings: Array[Dictionary]) -> void:
	var near := {}
	for crossing in crossings:
		for cell in _cells(Rect2(crossing.at, Vector2.ZERO).grow(REACH + CELL)):
			near[cell] = true
		if _budget:
			await _budget.check()
	var walked: Array[Array] = []
	for street in streets:
		if _budget:
			await _budget.check()
		if street.level == "tunnel":
			continue
		if street.kind == "service":
			for i in range(1, street.points.size()):
				_file(_lane_grid, _lanes.size(), street.points[i - 1], street.points[i])
				_lanes.append([street.points[i - 1], street.points[i], street.half])
			continue
		for i in range(1, street.points.size()):
			var a: Vector2 = street.points[i - 1]
			var b: Vector2 = street.points[i]
			if a.distance_to(b) < 0.05 or not _cells(Rect2(a, Vector2.ZERO).expand(b)).any(func(cell: Vector2i) -> bool: return near.has(cell)):
				continue
			_file(_street_grid, _streets.size(), a, b)
			_streets.append([a, b, street.half])
			if WALKED.has(street.kind):
				walked.append(_streets[-1])
	# Point -> the ways streets leave it: [angle, distance to the sidewalk].
	var bends := {}
	for piece in walked:
		var a: Vector2 = piece[0]
		var b: Vector2 = piece[1]
		var out: float = piece[2] + INSET
		var side := (b - a).normalized().orthogonal() * out
		_add_line(a + side, b + side)
		_add_line(a - side, b - side)
		bends.get_or_add(Vector2i((a * 2.0).round()), [a]).append([(b - a).angle(), out])
		bends.get_or_add(Vector2i((b * 2.0).round()), [b]).append([(a - b).angle(), out])
		if _budget:
			await _budget.check()
	for bend: Array in bends.values():
		if _budget:
			await _budget.check()
		var at: Vector2 = bend.pop_front()
		if bend.size() < 2:
			continue # a dead end; sidewalks do not go round it
		bend.sort()
		for i in bend.size():
			var from: Array = bend[i]
			var to: Array = bend[(i + 1) % bend.size()]
			# Only the outside of a bend is left open. Inside, the two lines meet.
			var turn := fposmod(to[0] - from[0], TAU) - PI
			if turn < 0.02:
				continue
			var steps := ceili(turn / (PI / 4.0))
			var last: Vector2 = at + Vector2.from_angle(from[0] + PI / 2.0) * from[1]
			for s in steps:
				var out := lerpf(from[1], to[1], (s + 0.5) / steps) / cos(turn / steps / 2.0)
				var next := at + Vector2.from_angle(from[0] + PI / 2.0 + turn * (s + 0.5) / steps) * out
				_add_line(last, next)
				last = next
			_add_line(last, at + Vector2.from_angle(to[0] - PI / 2.0) * to[1])


## Adds the parts of a line that are in this tile and outside every street.
func _add_line(a: Vector2, b: Vector2) -> void:
	for part in _outside_streets(a, b):
		if not _inside.has_point(part[0]) or not _inside.has_point(part[1]):
			var cut := Geometry2D.intersect_polyline_with_polygon(part, WorldMap._rect_polygon(_inside))
			if cut.is_empty() or cut[0].size() < 2:
				continue
			part = cut[0]
		var steps := maxi(1, ceili(part[0].distance_to(part[1]) / STEP))
		var last := _node(part[0])
		for s in range(1, steps + 1):
			var next := _node(part[0].lerp(part[1], float(s) / steps))
			_link(last, next)
			last = next


## The parts of a line that keep a sidewalk's distance from every street. Where
## two streets meet, their lines are cut at exactly the same corner.
func _outside_streets(a: Vector2, b: Vector2) -> Array[PackedVector2Array]:
	var length := a.distance_to(b)
	if length < 0.01:
		return []
	var taken: Array[Vector2] = []
	for n in _near(_street_grid, Rect2(a, Vector2.ZERO).expand(b).grow(20.0)):
		var piece := _streets[n]
		var span := _span_inside(a, (b - a) / length, piece[0], piece[1], piece[2] + INSET - 0.02)
		if span.x < length and span.y > 0.0 and span.x < span.y:
			taken.append(span)
	taken.sort()
	var parts: Array[PackedVector2Array] = []
	var free := 0.0
	taken.append(Vector2(length, length))
	for span in taken:
		if span.x - free > 0.05:
			parts.append(PackedVector2Array([a.lerp(b, free / length), a.lerp(b, minf(span.x, length) / length)]))
		free = maxf(free, span.y)
	return parts


## Where a line is within `reach` of the piece from p to q, as distances along
## it. The end is before the start when it never is.
static func _span_inside(from: Vector2, way: Vector2, p: Vector2, q: Vector2, reach: float) -> Vector2:
	var span := Vector2(INF, -INF)
	# Near either end...
	for end: Vector2 in [p, q]:
		var middle := (end - from).dot(way)
		var half := reach * reach - (end - from - way * middle).length_squared()
		if half > 0.0:
			span = Vector2(minf(span.x, middle - sqrt(half)), maxf(span.y, middle + sqrt(half)))
	# ...or beside the length between them.
	var length := p.distance_to(q)
	var along := (q - p) / length
	var low := -INF
	var high := INF
	for limit: Array in [[along, 0.0, length], [along.orthogonal(), -reach, reach]]:
		var start: float = (from - p).dot(limit[0])
		var speed: float = way.dot(limit[0])
		if absf(speed) < 1.0e-6:
			if start <= limit[1] or start >= limit[2]:
				return span
			continue
		var one: float = (limit[1] - start) / speed
		var other: float = (limit[2] - start) / speed
		low = maxf(low, minf(one, other))
		high = minf(high, maxf(one, other))
	if low < high:
		span = Vector2(minf(span.x, low), maxf(span.y, high))
	return span


func _tie_loose_ends() -> void:
	var loose := {}
	for n in _nodes.size():
		if _links[n].size() == 1:
			loose.get_or_add(_cell(_nodes[n]), PackedInt32Array()).append(n)
	for n in _nodes.size():
		if _links[n].size() != 1:
			continue
		if _budget:
			await _budget.check()
		var best := LOOSE_ENDS
		var other := -1
		for k in _near(loose, Rect2(_nodes[n], Vector2.ZERO).grow(LOOSE_ENDS)):
			if k != n and _links[k].size() == 1 and not _links[n].has(k) and _nodes[k].distance_to(_nodes[n]) < best \
					and _off_streets((_nodes[k] + _nodes[n]) / 2.0):
				best = _nodes[k].distance_to(_nodes[n])
				other = k
		if other >= 0:
			_link(n, other)


# --- Choosing ---

## Joins one end of a crosswalk to the nearest sidewalk, mapped or not, and
## notes where new sidewalks may set out from.
func _land(crossing: Dictionary, side: float, seeds: PackedInt32Array) -> void:
	var out: Vector2 = crossing.along.orthogonal() * side
	var kerb: Vector2 = crossing.at + out * crossing.width / 2.0
	var aim := kerb + out * INSET
	if not _inside.has_point(aim):
		return
	var beyond := func(spot: Vector2) -> bool: return (spot - kerb).dot(out) > WIDTH / 4.0
	var paved := _nearest_mapped(aim, SAME_WALK)
	if paved.is_finite() and not beyond.call(paved):
		paved = Vector2.INF
	# The map often has a path over the crosswalk already.
	if paved.is_finite() and not _nearest_mapped(kerb, WIDTH * 0.75).is_finite() and _is_free(kerb, paved):
		_pave_way(kerb, out, paved)
	var close: Array[Vector2] = [] # [distance, node], to try the nearest first
	for n in _near(_node_grid, Rect2(aim, Vector2.ZERO).grow(LAND_REACH)):
		if _nodes[n].distance_to(aim) < LAND_REACH and beyond.call(_nodes[n]):
			close.append(Vector2(_nodes[n].distance_to(aim), n))
	close.sort()
	if paved.is_finite() and (close.is_empty() or _is_mapped(int(close[0].y))):
		return
	for found in close:
		var start := int(found.y)
		if not _has_room(start) or not _is_free(kerb, _nodes[start]):
			continue
		seeds.append(start)
		_anchored[start] = true
		if not paved.is_finite():
			_pave_way(kerb, out, _nodes[start])
		elif _nearest_mapped(_nodes[start], SAME_WALK).is_finite():
			# A mapped path that ends here still has to meet what sets out from here.
			_join(_nodes[start], _nearest_mapped(_nodes[start], SAME_WALK))
		return


## Follows the lines out from the crosswalks, as far as the rules let it.
func _grow(seeds: PackedInt32Array) -> void:
	var queue: Array[int] = []
	for n in seeds:
		_far[n] = 0.0
		queue.append(n)
	var at := 0
	while at < queue.size():
		var n := queue[at]
		at += 1
		if at % 4 == 0 and _budget:
			await _budget.check()
		for k in _links[n]:
			var middle := (_nodes[n] + _nodes[k]) / 2.0
			if _is_beside_mapped(middle, (_nodes[k] - _nodes[n]).normalized()):
				if _anchored.get(n) == null:
					_anchored[n] = true
					var paved := _nearest_mapped(_nodes[n], SAME_WALK + STEP)
					if paved.is_finite() and _is_free(_nodes[n], paved):
						_join(_nodes[n], paved)
				continue
			if not _has_room(k) or not _is_free(_nodes[n], _nodes[k]) or _is_along_lane(_nodes[n], _nodes[k]):
				continue
			var far: float = _far[n] + _nodes[n].distance_to(_nodes[k])
			if far > REACH:
				continue
			_keep(n, k)
			if far < _far.get(k, INF) - 0.01:
				_far[k] = far
				queue.append(k)


## Takes back ends that lead nowhere, and tails too short to be worth walking.
func _trim() -> void:
	for n: int in _kept.keys():
		while _kept[n].size() == 1 and not _may_end(n):
			var before: int = _kept[n][0]
			_unkeep(n, before)
			n = before
		if _budget:
			await _budget.check()
	for n: int in _kept.keys():
		if _budget:
			await _budget.check()
		if _kept[n].size() != 1 or _anchored.has(n):
			continue
		var tail := PackedInt32Array([n, _kept[n][0]])
		var length := _nodes[n].distance_to(_nodes[tail[1]])
		while length < SHORT_TAIL and _kept[tail[-1]].size() == 2 and not _anchored.has(tail[-1]):
			var ends: PackedInt32Array = _kept[tail[-1]]
			tail.append(ends[1] if ends[0] == tail[-2] else ends[0])
			length += _nodes[tail[-1]].distance_to(_nodes[tail[-2]])
		if length < SHORT_TAIL:
			for i in range(1, tail.size()):
				_unkeep(tail[i - 1], tail[i])


func _may_end(n: int) -> bool:
	return _anchored.has(n) or _far[n] < LANDING or not _outlines_near(_nodes[n], LAST_HOUSE).is_empty()


## Turns the links kept into lines, each as long as it can be, so that slabs run
## on through corners.
func _draw_lines() -> void:
	for ends_only: bool in [true, false]: # then closed loops, which have no ends
		for n: int in _kept:
			if ends_only and _kept[n].size() == 2:
				continue
			while not _kept[n].is_empty():
				var line := PackedVector2Array([_nodes[n]])
				var here := n
				while not _kept[here].is_empty():
					var next: int = _kept[here][0]
					var branches: bool = _kept[next].size() > 2
					_unkeep(here, next)
					line.append(_nodes[next])
					here = next
					if branches:
						break
				walks.append(_straighten(line))
				if _budget:
					await _budget.check()


## Drops the points that do not bend a line.
static func _straighten(line: PackedVector2Array) -> PackedVector2Array:
	var kept := PackedVector2Array([line[0]])
	for i in range(1, line.size() - 1):
		var on := Geometry2D.get_closest_point_to_segment(line[i], kept[-1], line[i + 1])
		if line[i].distance_to(on) > 0.08:
			kept.append(line[i])
	kept.append(line[-1])
	return kept


# --- Room ---

## True when a sidewalk fits at a node, which may move it closer to the street.
func _has_room(n: int) -> bool:
	if _room[n] == Room.UNKNOWN:
		var spot: Variant = _find_room(_nodes[n])
		_room[n] = Room.BLOCKED if spot == null else Room.OPEN
		if spot != null:
			_nodes[n] = spot
	return _room[n] == Room.OPEN


func _find_room(spot: Vector2) -> Variant:
	var reach := WIDTH / 2.0 + WALL_GAP
	var moved := spot
	for attempt in 4:
		var push := Vector2.ZERO
		for outline in _outlines_near(moved, reach):
			push = _bigger(push, _push_from(moved, outline, reach))
		for fence: Dictionary in _world.fences_near(Rect2(moved, Vector2.ZERO).grow(reach)):
			push = _bigger(push, _push_from_line(moved, fence.points, WIDTH / 2.0 + FENCE_GAP))
		if push.length() < 0.05:
			if moved != spot and not _off_streets(moved):
				return null
			for area: Dictionary in _world.areas_in(WorldMap.chunk_of(moved)):
				if area.kind == "water" and Geometry2D.is_point_in_polygon(moved, area.polygon):
					return null
			return moved
		moved += push
	return null


static func _bigger(one: Vector2, other: Vector2) -> Vector2:
	return one if one.length_squared() > other.length_squared() else other


## The way out from inside or beside a building.
static func _push_from(spot: Vector2, outline: PackedVector2Array, reach: float) -> Vector2:
	var closed := outline.duplicate()
	closed.append(outline[0])
	if not Geometry2D.is_point_in_polygon(spot, outline):
		return _push_from_line(spot, closed, reach)
	var on := _closest(spot, closed)
	return (on - spot).normalized() * (on.distance_to(spot) + reach + 0.02)


static func _push_from_line(spot: Vector2, line: PackedVector2Array, reach: float) -> Vector2:
	var on := _closest(spot, line)
	var away := on.distance_to(spot)
	return (spot - on).normalized() * (reach + 0.02 - away) if away < reach else Vector2.ZERO


static func _closest(spot: Vector2, line: PackedVector2Array) -> Vector2:
	var best := Vector2.INF
	for i in range(1, line.size()):
		var on := Geometry2D.get_closest_point_to_segment(spot, line[i - 1], line[i])
		if on.distance_squared_to(spot) < best.distance_squared_to(spot):
			best = on
	return best


## Outlines of the buildings within `reach` of a spot.
func _outlines_near(spot: Vector2, reach: float) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	for id in _world.buildings_near(Rect2(spot, Vector2.ZERO).grow(reach)):
		if _world.contains(id, spot, reach):
			found.append(_world.buildings[id])
	for outline in _edge_buildings:
		if WorldMap._bounds_of(outline).grow(reach).has_point(spot) \
				and (Geometry2D.is_point_in_polygon(spot, outline) or WorldMap._distance_to_outline(spot, outline) < reach):
			found.append(outline)
	return found


## True when a sidewalk here would not lie on a street.
func _off_streets(spot: Vector2) -> bool:
	for n in _near(_street_grid, Rect2(spot, Vector2.ZERO).grow(20.0)):
		var piece := _streets[n]
		if Geometry2D.get_closest_point_to_segment(spot, piece[0], piece[1]).distance_to(spot) < piece[2] + WIDTH / 2.0 - 0.05:
			return false
	return true


## True when no building stands between two points close together.
func _is_free(a: Vector2, b: Vector2) -> bool:
	return _outlines_near((a + b) / 2.0, WIDTH / 2.0).is_empty()


## True when a driveway or lane covers a stretch of sidewalk lengthwise.
func _is_along_lane(a: Vector2, b: Vector2) -> bool:
	var along := (b - a).normalized()
	for n in _near(_lane_grid, Rect2((a + b) / 2.0, Vector2.ZERO).grow(8.0)):
		var lane := _lanes[n]
		if absf((lane[1] - lane[0]).normalized().dot(along)) > 0.9 \
				and Geometry2D.get_closest_point_to_segment((a + b) / 2.0, lane[0], lane[1]).distance_to((a + b) / 2.0) < lane[2] + WIDTH / 4.0:
			return true
	return false


# --- Mapped sidewalks ---

func _nearest_mapped(spot: Vector2, reach: float) -> Vector2:
	var best := Vector2.INF
	for n in _near(_mapped_grid, Rect2(spot, Vector2.ZERO).grow(reach)):
		var on := Geometry2D.get_closest_point_to_segment(spot, _mapped[n][0], _mapped[n][1])
		if on.distance_to(spot) < minf(reach, best.distance_to(spot)):
			best = on
	return best


## True when the map has a sidewalk here, going the same way.
func _is_beside_mapped(spot: Vector2, along: Vector2) -> bool:
	for n in _near(_mapped_grid, Rect2(spot, Vector2.ZERO).grow(SAME_WALK)):
		var piece := _mapped[n]
		if absf((piece[1] - piece[0]).normalized().dot(along)) > 0.8 \
				and Geometry2D.get_closest_point_to_segment(spot, piece[0], piece[1]).distance_to(spot) < SAME_WALK:
			return true
	return false


## True when the map has a sidewalk along every way on from a node.
func _is_mapped(n: int) -> bool:
	for k in _links[n]:
		if not _is_beside_mapped((_nodes[n] + _nodes[k]) / 2.0, (_nodes[k] - _nodes[n]).normalized()):
			return false
	return true


# --- Lines and points ---

## Joins a kerb to the sidewalk at `to`: straight on from the crosswalk, and then
## along the sidewalk's own line, which may start a little to one side.
func _pave_way(kerb: Vector2, out: Vector2, to: Vector2) -> void:
	var turn := kerb + out * (to - kerb).dot(out)
	if turn.distance_to(to) > WIDTH / 2.0 and _is_free(turn, turn):
		joins.append(PackedVector2Array([kerb, turn, to]))
	elif turn.distance_to(to) > WIDTH / 2.0:
		_join(kerb, to)
	else:
		_join(kerb, turn)


## Adds a short way from a to the middle of the sidewalk at b. It lies under the
## sidewalk there (see MapChunk._add_roads), so nothing shows twice.
func _join(a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) > WIDTH / 2.0:
		joins.append(PackedVector2Array([a, b]))


func _node(spot: Vector2) -> int:
	for n in _near(_node_grid, Rect2(spot, Vector2.ZERO).grow(0.5)):
		if _nodes[n].distance_to(spot) < 0.5:
			return n
	_nodes.append(spot)
	_links.append(PackedInt32Array())
	_room.append(Room.UNKNOWN)
	_node_grid.get_or_add(_cell(spot), PackedInt32Array()).append(_nodes.size() - 1)
	return _nodes.size() - 1


func _link(a: int, b: int) -> void:
	if a != b and not _links[a].has(b):
		_links[a].append(b)
		_links[b].append(a)


func _keep(a: int, b: int) -> void:
	for pair: Array in [[a, b], [b, a]]:
		var ends: PackedInt32Array = _kept.get(pair[0], PackedInt32Array())
		if not ends.has(pair[1]):
			ends.append(pair[1])
			_kept[pair[0]] = ends


func _unkeep(a: int, b: int) -> void:
	for pair: Array in [[a, b], [b, a]]:
		var ends: PackedInt32Array = _kept[pair[0]]
		ends.remove_at(ends.find(pair[1]))
		_kept[pair[0]] = ends


static func _cell(spot: Vector2) -> Vector2i:
	return Vector2i((spot / CELL).floor())


static func _cells(rect: Rect2) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var low := _cell(rect.position)
	var high := _cell(rect.end)
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			found.append(Vector2i(x, y))
	return found


static func _file(grid: Dictionary, number: int, a: Vector2, b: Vector2) -> void:
	for cell in _cells(Rect2(a, Vector2.ZERO).expand(b)):
		grid.get_or_add(cell, PackedInt32Array()).append(number)


## Numbers filed in the cells a rectangle touches. One filed in several cells
## can come up more than once.
static func _near(grid: Dictionary, rect: Rect2) -> PackedInt32Array:
	var found := PackedInt32Array()
	for cell in _cells(rect):
		if grid.has(cell):
			found.append_array(grid[cell])
	return found
