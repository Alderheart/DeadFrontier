class_name SidewalkMaker
extends RefCounted
## Lays out the sidewalks of a tile: the mapped ones, and made-up ones that fill the
## gaps between them, so that every crosswalk leads somewhere. SidewalkSlabs draws
## them. The rules, and what holds each one up:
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
##    Mapped ones that run beside a street use the same line as made-up ones, so
##    there is only ever one there and corners are square (_adopt).
## 6. It goes no further than REACH from a crosswalk, so crosswalks up to twice
##    that apart are connected (_grow).
## 7. It does not run out into empty land: past the last building it stops,
##    unless it is on its way to another crosswalk or sidewalk (_trim).
## 8. The way from a crosswalk leaves the sidewalk at a right angle, and at the
##    corner itself if that is close (_pave_from_link). Over a lane, the crosswalk
##    is moved to where the sidewalk crosses it (_line_up).
##
## Nothing here is random, so the same tile always gets the same sidewalks.

## Streets that get sidewalks. Others only stop them.
const WALKED := ["minor", "tertiary", "secondary", "primary"]
## All of these are world units.
const WIDTH := WorldMap.ROAD_WIDTHS.path * WorldMap.SCALE
## From the kerb to the middle of a sidewalk.
const INSET := WorldMap.VERGE * WorldMap.SCALE + WIDTH / 2.0
const REACH := 165.0
## Clear ground between a sidewalk's side and a wall, or a fence.
const WALL_GAP := 0.5
const FENCE_GAP := 0.3
## Clear ground between the street and a sidewalk squeezed towards it.
const KERB_GAP := 0.3
## A mapped path this close, and going the same way, is this street's sidewalk.
const SAME_WALK := 11.5
## A gap up to this long between mapped sidewalks is filled, as at a corner that is
## cut short on the map.
const GAP := 14.0
## Other mapped paths shorter than this are bits left over at corners.
const SCRAP := 4.5
## How far a mapped path is taken to meet the sidewalk it was mapped up to.
const MEETS := 12.5
## A crosswalk this close to a corner is joined to the corner.
const CORNER_SNAP := 1.2
## The same where a mapped path crosses without paint, which can be further off.
const PATH_SNAP := 5.0
## A crosswalk over a lane this close to a sidewalk is put in line with it.
const LINE_UP := 7.6
## Ways to the kerb end this far under the street, whose edge is ragged.
const UNDER_STREET := 0.4
## A sidewalk leads on past the last building for up to this far...
const LAST_HOUSE := 15.0
## ...and a crosswalk gets this much of one each way even with nothing around.
const LANDING := 12.5
## Ends shorter than this are left off.
const SHORT_TAIL := 9.0
## The most a crosswalk's end can be from the sidewalk it is joined to.
const LAND_REACH := 9.0
## Two loose ends this close are joined, as where a street changes width.
const LOOSE_ENDS := 5.7
## Sidewalks are worked out in steps this long.
const STEP := 3.2
const CELL := 32.0

enum Room { UNKNOWN, OPEN, BLOCKED }

## Results, as lines down the middle: made-up sidewalks, mapped ones, and the short
## ways that join them to crosswalks and to each other.
var walks: Array[PackedVector2Array] = []
var mapped_walks: Array[PackedVector2Array] = []
var joins: Array[PackedVector2Array] = []
## The same sidewalks for SidewalkSlabs: { "line", "made" }, each as long as it can
## be, whether mapped or not. Those that others end at come first.
var chains: Array[Dictionary] = []

var _world: WorldMap
## Outlines of buildings that reach into the tile but belong to the next one.
var _edge_buildings: Array[PackedVector2Array] = []
var _edge_grid := {}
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
## Mapped paths that are not beside a street.
var _loose_paths: Array[PackedVector2Array] = []
## Everywhere a sidewalk could go: points, and which are linked.
var _nodes := PackedVector2Array()
var _links: Array[PackedInt32Array] = []
var _node_grid := {}
var _room := PackedByteArray()
## Node -> how far along the sidewalks the nearest crosswalk is.
var _far := {}
## The links chosen: node -> nodes.
var _kept := {}
## Links that are mapped sidewalks, as [lower node, higher node], and their nodes.
var _adopted := {}
var _adopted_nodes := {}
## Nodes a sidewalk may end at.
var _anchored := {}
## Node -> directions in which ways to the kerb leave it.
var _ramps := {}
var _budget: FrameBudget


## `streets` as WorldMap.add_tile() reads them, `mapped` the lines of paved
## paths as the map has them, and `crossings` as StreetObjects makes them.
func make(world: WorldMap, tile_rect: Rect2, streets: Array[Dictionary], mapped: Array[PackedVector2Array],
		crossings: Array[Dictionary], edge_buildings: Array[PackedVector2Array], budget: FrameBudget = null) -> void:
	if crossings.is_empty() and mapped.is_empty():
		return
	_world = world
	_inside = tile_rect
	_edge_buildings = edge_buildings
	for i in edge_buildings.size():
		var box := WorldMap._bounds_of(edge_buildings[i])
		_file(_edge_grid, i, box.position, box.end)
		if _budget:
			await _budget.check()
	_budget = budget
	await _trace_streets(streets, crossings, mapped)
	await _tie_loose_ends()
	await _adopt(mapped)
	for line in _loose_paths:
		for i in range(1, line.size()):
			_file(_mapped_grid, _mapped.size(), line[i - 1], line[i])
			_mapped.append([line[i - 1], line[i]])
		if _budget:
			await _budget.check()
	var seeds := PackedInt32Array()
	for crossing in crossings:
		if not _line_up(crossing, crossings, seeds):
			for side: float in [-1.0, 1.0]:
				_land(crossing, side, seeds)
		if _budget:
			await _budget.check()
	for crossing in await _unpainted(mapped, crossings):
		for side: float in [-1.0, 1.0]:
			_land_path(crossing, side)
		if _budget:
			await _budget.check()
	await _grow(seeds)
	await _trim()
	await _run_to_kerbs()
	await _draw_lines()


# --- Where sidewalks could go ---

## Lays a line down each side of every street near a crosswalk or a mapped path, and
## round the outside of its bends.
func _trace_streets(streets: Array[Dictionary], crossings: Array[Dictionary], mapped: Array[PackedVector2Array]) -> void:
	var near := {}
	for crossing in crossings:
		for cell in _cells(Rect2(crossing.at, Vector2.ZERO).grow(REACH + CELL)):
			near[cell] = true
		if _budget:
			await _budget.check()
	for line in mapped:
		for i in range(1, line.size()):
			for cell in _cells(Rect2(line[i - 1], Vector2.ZERO).expand(line[i]).grow(CELL)):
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
			# A bridge's deck is only as wide as its road, so none is made up along it.
			if WALKED.has(street.kind) and street.level != "bridge":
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


# --- Sidewalks the map has ---

## Sorts mapped paths into sidewalks beside a street, which take over the lines made
## for made-up ones, and the rest. The map draws them a little off from our streets,
## doubles them and cuts corners, so their own points are no use beside a street.
func _adopt(mapped: Array[PackedVector2Array]) -> void:
	var pairs: Array[Vector2i] = []
	var grid := {}
	for n in _nodes.size():
		for k in _links[n]:
			if k > n:
				_file(grid, pairs.size(), _nodes[n], _nodes[k])
				pairs.append(Vector2i(n, k))
		if _budget:
			await _budget.check()
	var rest: Array[PackedVector2Array] = []
	for line in mapped:
		var run := PackedVector2Array()
		for step in _steps(line):
			var pair := _link_beside(step[0], step[1], pairs, grid)
			if pair.x < 0:
				if run.is_empty():
					run.append(step[0])
				run.append(step[1])
				continue
			_adopt_link(pair.x, pair.y)
			if not run.is_empty():
				rest.append(run)
				run = PackedVector2Array()
		if not run.is_empty():
			rest.append(run)
		if _budget:
			await _budget.check()
	await _fill_gaps()
	await _drop_scraps()
	for n: int in _adopted_nodes:
		_anchored[n] = true
		if not _has_room(n):
			_squeeze(n)
			_room[n] = Room.OPEN
		if _budget:
			await _budget.check()
	if _budget:
		await _budget.check()
	var kept := {}
	for i in pairs.size():
		if _adopted.has(pairs[i]):
			_file(kept, i, _nodes[pairs[i].x], _nodes[pairs[i].y])
		if _budget:
			await _budget.check()
	for line in await _chain_up(rest, _budget):
		_add_loose(line, pairs, kept)
		if _budget:
			await _budget.check()


## A line in short pieces: [a, b].
static func _steps(line: PackedVector2Array) -> Array[Array]:
	var found: Array[Array] = []
	for i in range(1, line.size()):
		var steps := ceili(line[i - 1].distance_to(line[i]) / (STEP * 0.8))
		for s in steps:
			found.append([line[i - 1].lerp(line[i], float(s) / steps), line[i - 1].lerp(line[i], float(s + 1) / steps)])
	return found


## Where the sidewalk of the street belongs that a bit of path runs beside.
func _link_beside(a: Vector2, b: Vector2, pairs: Array[Vector2i], grid: Dictionary) -> Vector2i:
	var middle := (a + b) / 2.0
	var along := (b - a).normalized()
	var best := SAME_WALK
	var found := Vector2i(-1, -1)
	for number in _near(grid, Rect2(middle, Vector2.ZERO).grow(SAME_WALK)):
		var pair := pairs[number]
		var way := (_nodes[pair.y] - _nodes[pair.x]).normalized()
		if absf(way.dot(along)) < 0.8:
			continue
		var away := Geometry2D.get_closest_point_to_segment(middle, _nodes[pair.x], _nodes[pair.y]).distance_to(middle)
		if away < best:
			best = away
			found = pair
	return found


func _adopt_link(a: int, b: int) -> void:
	_keep(a, b)
	_adopted[Vector2i(mini(a, b), maxi(a, b))] = true
	_adopted_nodes[a] = true
	_adopted_nodes[b] = true


## Joins the ends of mapped sidewalks that are a short way apart, along the lines
## between them, which turn corners but never cross a street.
func _fill_gaps() -> void:
	for start: int in _adopted_nodes.keys():
		if _budget:
			await _budget.check()
		if _kept[start].size() != 1:
			continue
		var from := { start: -1 }
		var far := { start: 0.0 }
		var queue: Array[int] = [start]
		var at := 0
		while at < queue.size():
			var n := queue[at]
			at += 1
			if n != start and _adopted_nodes.has(n):
				while from[n] >= 0:
					_adopt_link(n, from[n])
					n = from[n]
				break
			for k in _links[n]:
				var way: float = far[n] + _nodes[n].distance_to(_nodes[k])
				if way < GAP and not from.has(k) and not (n == start and _kept[start].has(k)):
					from[k] = n
					far[k] = way
					queue.append(k)


## Gives up bits of sidewalk too short to be one, as beside a path that crosses
## the street at a slant.
func _drop_scraps() -> void:
	var seen := {}
	for start: int in _adopted_nodes.keys():
		if _budget:
			await _budget.check()
		if seen.has(start):
			continue
		seen[start] = true
		var group: Array[int] = [start]
		var length := 0.0
		var at := 0
		while at < group.size():
			var n := group[at]
			at += 1
			for k: int in _kept[n]:
				length += _nodes[n].distance_to(_nodes[k]) / 2.0
				if not seen.has(k):
					seen[k] = true
					group.append(k)
		if length >= SHORT_TAIL:
			continue
		for n in group:
			for k: int in _kept[n]:
				_adopted.erase(Vector2i(mini(n, k), maxi(n, k)))
		for n in group:
			_kept.erase(n)
			_adopted_nodes.erase(n)


## Moves a node of a mapped sidewalk as near to the street as it can be. The map
## says it is there, so it is not left out where a building stands too close.
func _squeeze(n: int) -> void:
	var best := INF
	for number in _near(_street_grid, Rect2(_nodes[n], Vector2.ZERO).grow(20.0)):
		var piece := _streets[number]
		var on := Geometry2D.get_closest_point_to_segment(_nodes[n], piece[0], piece[1])
		var away := on.distance_to(_nodes[n])
		if away - piece[2] < best and away > 0.1 and away - piece[2] < INSET + 0.5:
			var spot: Vector2 = on + (_nodes[n] - on) / away * (piece[2] + KERB_GAP + WIDTH / 2.0)
			if _off_streets(spot):
				best = away - piece[2]
				_nodes[n] = spot
				return


## Puts lines that share an end together, the two straightest where more meet.
static func _chain_up(lines: Array[PackedVector2Array], budget: FrameBudget = null) -> Array[PackedVector2Array]:
	var ends := {}
	for i in lines.size():
		if budget:
			await budget.check()
		for last: bool in [false, true]:
			var at := lines[i][-1] if last else lines[i][0]
			ends.get_or_add(Vector2i((at * 4.0).round()), []).append([i, last])
	var next := {} # [line, at its last point] -> the same of the line that follows
	for meeting: Array in ends.values():
		if budget:
			await budget.check()
		while meeting.size() > 1:
			var best := 0.2
			var pick := []
			for i in meeting.size():
				for j in range(i + 1, meeting.size()):
					var straight := _way_out(lines, meeting[i]).dot(-_way_out(lines, meeting[j]))
					if straight > best and meeting[i][0] != meeting[j][0]:
						best = straight
						pick = [meeting[i], meeting[j]]
			if pick.is_empty():
				break
			next[pick[0]] = pick[1]
			next[pick[1]] = pick[0]
			meeting.erase(pick[0])
			meeting.erase(pick[1])
	var used := {}
	var found: Array[PackedVector2Array] = []
	for ends_only: bool in [true, false]: # then rings
		for i in lines.size():
			if budget:
				await budget.check()
			for last: bool in [false, true]:
				if used.has(i) or ends_only and next.has([i, last]):
					continue
				var line := PackedVector2Array()
				var here := [i, last]
				while not used.has(here[0]):
					used[here[0]] = true
					var piece := lines[here[0]].duplicate()
					if here[1]:
						piece.reverse()
					line.append_array(piece if line.is_empty() else piece.slice(1))
					here = next.get([here[0], not here[1]], here)
				found.append(line)
	return found


## The direction in which a line sets off from one of its ends.
static func _way_out(lines: Array[PackedVector2Array], end: Array) -> Vector2:
	var line := lines[end[0]]
	return (line[-2] - line[-1]).normalized() if end[1] else (line[1] - line[0]).normalized()


## Keeps the parts of a mapped path that are off the streets and not beside a
## crosswalk, and takes their ends to the sidewalks they led to.
func _add_loose(line: PackedVector2Array, pairs: Array[Vector2i], kept: Dictionary) -> void:
	var run := PackedVector2Array()
	var steps := _steps(line)
	steps.append([])
	for step in steps:
		if not step.is_empty() and _is_loose((step[0] + step[1]) / 2.0, pairs, kept):
			if run.is_empty():
				run.append(step[0])
			run.append(step[1])
			continue
		if not run.is_empty():
			run = _straighten(run)
			var length := 0.0
			for i in range(1, run.size()):
				length += run[i - 1].distance_to(run[i])
			var met := PackedVector2Array()
			for last: bool in [false, true]:
				var end := run[-1] if last else run[0]
				var on := _nearest_link(end, MEETS, pairs, kept)
				if on.is_finite() and _inside.grow(-1.0).has_point(end) and _off_streets((on + end) / 2.0):
					met.append(on)
					if last:
						run.append(on)
					else:
						run.insert(0, on)
			# One that leaves a sidewalk only to come right back is a flare at a driveway.
			if met.is_empty() and length < SHORT_TAIL and _outlines_near(run[0], MEETS / 2.0).is_empty() and _outlines_near(run[-1], MEETS / 2.0).is_empty():
				length = 0.0 # cut off from everything
			if length > SCRAP and not (met.size() == 2 and length < SHORT_TAIL * 2.0 and met[0].distance_to(met[1]) < SHORT_TAIL * 2.0):
				for piece in Geometry2D.intersect_polyline_with_polygon(run, WorldMap._rect_polygon(_inside)):
					if piece.size() > 1:
						_loose_paths.append(piece)
		run = PackedVector2Array()


func _is_loose(spot: Vector2, pairs: Array[Vector2i], kept: Dictionary) -> bool:
	var beside := false
	for n in _near(_street_grid, Rect2(spot, Vector2.ZERO).grow(20.0)):
		var piece := _streets[n]
		var away: float = Geometry2D.get_closest_point_to_segment(spot, piece[0], piece[1]).distance_to(spot) - piece[2]
		if away < 0.0:
			return false
		beside = beside or away < INSET
	# Between the kerb and a sidewalk there is only the way from a crosswalk.
	return not beside or not _nearest_link(spot, MEETS, pairs, kept).is_finite()


func _nearest_link(spot: Vector2, reach: float, pairs: Array[Vector2i], grid: Dictionary) -> Vector2:
	var best := Vector2.INF
	for number in _near(grid, Rect2(spot, Vector2.ZERO).grow(reach)):
		var on := Geometry2D.get_closest_point_to_segment(spot, _nodes[pairs[number].x], _nodes[pairs[number].y])
		if on.distance_to(spot) < minf(reach, best.distance_to(spot)):
			best = on
	return best


## Where a mapped path crosses a street without a crosswalk, in the form of one.
func _unpainted(mapped: Array[PackedVector2Array], crossings: Array[Dictionary]) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var grid := {}
	for crossing in crossings:
		grid.get_or_add(_cell(crossing.at), []).append(crossing)
	for line in mapped:
		for i in range(1, line.size()):
			var way := (line[i] - line[i - 1]).normalized()
			var tried := {}
			for n in _near(_street_grid, Rect2(line[i - 1], Vector2.ZERO).expand(line[i])):
				if tried.has(n):
					continue
				tried[n] = true
				var piece := _streets[n]
				var along: Vector2 = (piece[1] - piece[0]).normalized()
				var at: Variant = Geometry2D.segment_intersects_segment(line[i - 1], line[i], piece[0], piece[1])
				if at == null or absf(way.dot(along)) > 0.7:
					continue
				var taken := false
				for cell in _cells(Rect2(at, Vector2.ZERO).grow(StreetObjects.SAME_CROSSING)):
					for other: Dictionary in grid.get(cell, []):
						taken = taken or absf(other.along.dot(along)) > 0.7 and other.at.distance_to(at) < StreetObjects.SAME_CROSSING
				if not taken:
					found.append({ "at": at, "along": along, "width": piece[2] * 2.0 })
					grid.get_or_add(_cell(at), []).append(found[-1])
		if _budget:
			await _budget.check()
	return found


# --- Choosing ---

## Where a sidewalk runs on across a lane, a crosswalk marked near it is moved onto
## it and needs no ways of its own. True if so.
func _line_up(crossing: Dictionary, crossings: Array[Dictionary], seeds: PackedInt32Array) -> bool:
	var out: Vector2 = crossing.along.orthogonal()
	var best := LINE_UP
	var start := -1
	var to := Vector2.INF
	for n in _near(_node_grid, Rect2(crossing.at, Vector2.ZERO).grow(LINE_UP + STEP)):
		for k in _links[n]:
			if absf((_nodes[k] - _nodes[n]).normalized().dot(out)) < 0.9:
				continue
			var at: Variant = Geometry2D.segment_intersects_segment(crossing.at - crossing.along * LINE_UP, crossing.at + crossing.along * LINE_UP, _nodes[n], _nodes[k])
			if at != null and crossing.at.distance_to(at) < best and _has_room(n):
				best = crossing.at.distance_to(at)
				start = n
				to = at
	if start < 0 or crossings.any(func(other: Dictionary) -> bool: return not is_same(other, crossing) and other.at.distance_to(to) < StreetObjects.CROSSING_DEPTH):
		return false
	crossing.at = to
	_anchored[start] = true
	seeds.append(start)
	return true


## Joins one end of a crosswalk to the nearest sidewalk, mapped or not, and
## notes where new sidewalks may set out from.
func _land(crossing: Dictionary, side: float, seeds: PackedInt32Array) -> void:
	var out: Vector2 = crossing.along.orthogonal() * side
	var kerb: Vector2 = crossing.at + out * crossing.width / 2.0
	var aim := kerb + out * INSET
	if not _inside.has_point(aim):
		return
	var beyond := func(spot: Vector2) -> bool: return (spot - kerb).dot(out) > WIDTH / 4.0
	if _pave_from_link(kerb, out, aim, CORNER_SNAP, seeds):
		return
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


## The same for a path that crosses without paint. Only a mapped sidewalk is worth
## leading to.
func _land_path(crossing: Dictionary, side: float) -> void:
	var out: Vector2 = crossing.along.orthogonal() * side
	var kerb: Vector2 = crossing.at + out * crossing.width / 2.0
	if _inside.has_point(kerb + out * INSET):
		_pave_from_link(kerb, out, kerb + out * INSET, PATH_SNAP, PackedInt32Array(), true)


## Joins a kerb to the line a sidewalk has, or could have, along it: at the corner if
## that is within `snap`, or else straight on from the crosswalk. False if there is no
## such line, or no room for it.
func _pave_from_link(kerb: Vector2, out: Vector2, aim: Vector2, snap: float, seeds: PackedInt32Array, mapped_only := false) -> bool:
	var best := INSET
	var found := Vector2i(-1, -1)
	var on := Vector2.INF
	for n in _near(_node_grid, Rect2(aim, Vector2.ZERO).grow(STEP + snap)):
		for k in _links[n]:
			if absf((_nodes[k] - _nodes[n]).normalized().dot(out)) > 0.5:
				continue
			var spot := Geometry2D.get_closest_point_to_segment(aim, _nodes[n], _nodes[k])
			var away := spot.distance_to(aim)
			if away < maxf(minf(best, INSET), snap) and away < best + 0.001 and (spot - kerb).dot(out) > WIDTH / 4.0 \
					and (not mapped_only or _adopted.has(Vector2i(mini(n, k), maxi(n, k)))):
				best = away
				found = Vector2i(n, k)
				on = spot
	if found.x < 0:
		return false
	var start := -1
	var near := snap
	for n in _near(_node_grid, Rect2(on, Vector2.ZERO).grow(snap)):
		if _nodes[n].distance_to(on) < near and _is_corner(n) and (not mapped_only or _adopted_nodes.has(n)):
			near = _nodes[n].distance_to(on)
			start = n
	if start < 0:
		for n: int in [found.x, found.y]:
			if _nodes[n].distance_to(on) < 0.5:
				start = n
	if start < 0:
		start = _split(found.x, found.y, on)
	if not _has_room(start):
		return false
	var from := _nodes[start] - out * (_nodes[start] - kerb).dot(out)
	if not _is_free(from, _nodes[start]):
		return false
	if _nodes[start].distance_to(from) > WIDTH / 2.0:
		if _ramps.get(start, []).any(func(other: Vector2) -> bool: return other.dot(out) > 0.7):
			return true
		_ramps.get_or_add(start, []).append(out)
		joins.append(PackedVector2Array([_reach_street(from, out) - out * UNDER_STREET, _nodes[start]]))
	if not mapped_only:
		_anchored[start] = true
		seeds.append(start)
	return true


## A spot at the kerb, moved on to where the street really starts. Beside the crosswalk
## itself the street may already have bent away.
func _reach_street(kerb: Vector2, out: Vector2) -> Vector2:
	for step in 7:
		var spot := kerb - out * step * 0.5
		for n in _near(_street_grid, Rect2(spot, Vector2.ZERO).grow(20.0)):
			var piece := _streets[n]
			if Geometry2D.get_closest_point_to_segment(spot, piece[0], piece[1]).distance_to(spot) < piece[2] + 0.05:
				return spot
	return kerb


## True where a line of sidewalk turns, or several meet.
func _is_corner(n: int) -> bool:
	if _links[n].size() != 2:
		return true
	return (_nodes[_links[n][0]] - _nodes[n]).normalized().dot((_nodes[_links[n][1]] - _nodes[n]).normalized()) > -0.8


## Adds a node on the link from a to b, which stays whatever it was.
func _split(a: int, b: int, spot: Vector2) -> int:
	var link := Vector2i(mini(a, b), maxi(a, b))
	var kept: bool = _kept.has(a) and _kept[a].has(b)
	var adopted := _adopted.has(link)
	var n := _nodes.size()
	_nodes.append(spot)
	_links.append(PackedInt32Array())
	_room.append(Room.OPEN if adopted else Room.UNKNOWN)
	_node_grid.get_or_add(_cell(spot), PackedInt32Array()).append(n)
	for pair: Array in [[a, b], [b, a]]:
		_links[pair[0]].remove_at(_links[pair[0]].find(pair[1]))
		_link(pair[0], n)
	if kept:
		_unkeep(a, b)
		_keep(a, n)
		_keep(n, b)
	if adopted:
		_adopted.erase(link)
		_adopt_link(a, n)
		_adopt_link(n, b)
		_anchored[n] = true
	return n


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
			if _adopted.has(Vector2i(mini(n, k), maxi(n, k))):
				continue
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
			if far < _far.get(k, INF) - 0.01 and not _adopted_nodes.has(k):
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


## Takes a sidewalk that ends facing a street, as at a side street, on to its kerb.
func _run_to_kerbs() -> void:
	for n: int in _kept:
		if _budget:
			await _budget.check()
		if _kept[n].size() != 1:
			continue
		var way := (_nodes[n] - _nodes[_kept[n][0]]).normalized()
		if _ramps.get(n, []).any(func(out: Vector2) -> bool: return out.dot(way) < -0.7):
			continue
		var best := INF
		for number in _near(_street_grid, Rect2(_nodes[n], Vector2.ZERO).grow(30.0)):
			var piece := _streets[number]
			var along: Vector2 = (piece[1] - piece[0]).normalized()
			if absf(along.dot(way)) > 0.5 or piece[0].distance_to(piece[1]) < STEP:
				continue
			var at: Variant = Geometry2D.segment_intersects_segment(_nodes[n], _nodes[n] + way * 30.0, piece[0], piece[1])
			if at != null:
				best = minf(best, _nodes[n].distance_to(at) - piece[2] / absf(along.cross(way)))
		if best > KERB_GAP and best < INSET * 1.3 and _is_free(_nodes[n], _nodes[n] + way * best):
			_ramps.get_or_add(n, []).append(-way)
			joins.append(PackedVector2Array([_nodes[n] + way * (best + UNDER_STREET), _nodes[n]]))


## Turns the links kept into lines, each as long as it can be, so that slabs run
## on through corners. Where more than two links meet, the straightest go on.
func _draw_lines() -> void:
	var next := {} # [from, node] -> the node after it
	for n: int in _kept:
		if _budget:
			await _budget.check()
		var ends: Array = Array(_kept[n])
		while ends.size() > 1:
			var best := INF
			var pick := []
			for i in ends.size():
				for j in range(i + 1, ends.size()):
					var bend := (_nodes[ends[i]] - _nodes[n]).normalized().dot((_nodes[ends[j]] - _nodes[n]).normalized())
					if bend < best:
						best = bend
						pick = [ends[i], ends[j]]
			next[[pick[0], n]] = pick[1]
			next[[pick[1], n]] = pick[0]
			ends.erase(pick[0])
			ends.erase(pick[1])
	for ends_only: bool in [true, false]: # then closed loops, which have no ends
		for n: int in _kept.keys():
			for first: int in _kept[n].duplicate():
				if not _kept[n].has(first) or ends_only and next.has([first, n]):
					continue
				var way := PackedInt32Array([n])
				var here := n
				var to := first
				while to >= 0 and _kept[here].has(to):
					_unkeep(here, to)
					way.append(to)
					var before := here
					here = to
					to = next.get([before, here], -1)
				_add_chain(way)
				if _budget:
					await _budget.check()
	for line in _loose_paths:
		mapped_walks.append(line)
	chains.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return one.length > other.length)
	for line in joins:
		chains.append({ "line": line, "made": true })
	for line in await _chain_up(_loose_paths, _budget):
		chains.append({ "line": _straighten(line), "made": false })
		if _budget:
			await _budget.check()
	if _budget:
		await _budget.empty(next)


## One sidewalk, by its nodes: whole for the slabs, and in mapped and made-up parts.
func _add_chain(way: PackedInt32Array) -> void:
	var line := PackedVector2Array([_nodes[way[0]]])
	var part := line.duplicate()
	var length := 0.0
	var made := false
	for i in range(1, way.size()):
		var spot := _nodes[way[i]]
		length += line[-1].distance_to(spot)
		line.append(spot)
		part.append(spot)
		var adopted := _is_adopted(way[i - 1], way[i])
		made = made or not adopted
		if i == way.size() - 1 or _is_adopted(way[i], way[i + 1]) != adopted:
			(mapped_walks if adopted else walks).append(_straighten(part))
			part = PackedVector2Array([spot])
	line = _straighten(line)
	if way[0] != way[-1]:
		# On past the way to a kerb that leaves its very end, to make a full corner.
		for last: bool in [false, true]:
			var at := line.size() - 1 if last else 0
			var out := (line[at] - line[at - 1 if last else 1]).normalized()
			if _ramps.get(way[-1 if last else 0], []).any(func(ramp: Vector2) -> bool: return absf(ramp.dot(out)) < 0.7):
				line[at] += out * WIDTH / 2.0
	chains.append({ "line": line, "made": made, "length": length })


func _is_adopted(a: int, b: int) -> bool:
	return _adopted.has(Vector2i(mini(a, b), maxi(a, b)))


## Drops the points that do not bend a line.
static func _straighten(line: PackedVector2Array) -> PackedVector2Array:
	var kept := PackedVector2Array([line[0]])
	for i in range(1, line.size() - 1):
		var on := Geometry2D.get_closest_point_to_segment(line[i], kept[-1], line[i + 1])
		if line[i].distance_to(on) > 0.12:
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
			if moved != spot and not _off_streets(moved, KERB_GAP - 0.05):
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
	for i in _near(_edge_grid, Rect2(spot, Vector2.ZERO).grow(reach)):
		var outline := _edge_buildings[i]
		if WorldMap._bounds_of(outline).grow(reach).has_point(spot) \
				and (Geometry2D.is_point_in_polygon(spot, outline) or WorldMap._distance_to_outline(spot, outline) < reach):
			found.append(outline)
	return found


## True when a sidewalk here would not lie on a street.
func _off_streets(spot: Vector2, gap := -0.05) -> bool:
	for n in _near(_street_grid, Rect2(spot, Vector2.ZERO).grow(20.0)):
		var piece := _streets[n]
		if Geometry2D.get_closest_point_to_segment(spot, piece[0], piece[1]).distance_to(spot) < piece[2] + WIDTH / 2.0 + gap:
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


# --- Mapped paths ---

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
		joins.append(PackedVector2Array([kerb - out * UNDER_STREET, turn, to]))
	elif turn.distance_to(to) > WIDTH / 2.0:
		_join(kerb, to)
	else:
		_join(kerb - out * UNDER_STREET, turn)


## Adds a short way from a to the middle of the sidewalk at b. SidewalkSlabs cuts
## it off at the sidewalk's side.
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
