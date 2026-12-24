class_name CurbMaker
extends RefCounted
## Makes up the curbs between streets and the ground beside them, a tile at a time.
## Only for looks: nobody bumps into them.
##
## 1. A curb runs all along the edge of the asphalt, round corners and dead ends.
## 2. Only streets have one. Alleys, car parks and driveways do not, and it is left
##    open where one of them meets a street.
## 3. It is lowered to the ground where a sidewalk, a path or a made-up driveway
##    comes out on the street, and slopes down to there.
##
## Buildings cut into it only when a chunk is built (see WorldMap.curbs_in()), once
## those of the next tile are known too.

const WIDTH := 0.4
const HEIGHT := 0.14
## Above the asphalt and its paint, or they flicker.
const LOWERED := 0.02
## From the edge of the asphalt to the curb's middle. It covers the edge a little.
const OUT := 0.1
const SLOPE := 0.6
## Ends this close together are one curb going on.
const JOINED := 0.4
const CELL := 8.0
const STRETCH := 26.0

## Results: { "points", "from", "to" }, with the height at each end. Only those that
## slope have two that differ, and they are straight.
var curbs: Array[Dictionary] = []

var _street: StreetObjects
var _covers := {}
## Cell of StreetObjects -> stretches of street near it, as in its _pieces.
var _streets := {}
## Road number -> outlines of what lowers its curb.
var _low := {}


## `paths` are the lines of sidewalks and paths, and `driveways` as DrivewayMaker
## makes them.
func make(street: StreetObjects, paths: Array[PackedVector2Array], driveways: Array[Dictionary], tile_rect: Rect2, budget: FrameBudget = null) -> void:
	_street = street
	await _find_streets(budget)
	for path in paths:
		var from := path[0]
		for i in range(1, path.size()):
			# Paths have a point every few meters, even where they run straight. Stretches
			# stay shorter than a street is wide, or _crossed() could miss one.
			if i < path.size() - 1 and from.distance_squared_to(path[i + 1]) < STRETCH * STRETCH \
					and absf((path[i] - from).normalized().cross((path[i + 1] - path[i]).normalized())) < 0.01:
				continue
			_lower_at(from, path[i])
			from = path[i]
		if budget:
			await budget.check()
	for driveway in driveways:
		for n in _crossed(driveway.points[0], driveway.points[-1], 1.0):
			_low.get_or_add(n, []).append(driveway.outline)
		if budget:
			await budget.check()
	var raised: Array[PackedVector2Array] = []
	var lowered: Array[PackedVector2Array] = []
	var near_tile := tile_rect.grow(WIDTH)
	for n in street._roads.size():
		var road: Dictionary = street._roads[n]
		if not LaneLines.KINDS.has(road.kind) or road.points.size() < 2 or not near_tile.intersects(WorldMap._bounds_of(road.points).grow(road.half + 1.0)):
			continue
		_edge_of(n, raised, lowered)
		if budget:
			await budget.check()
	for line in await _joined(lowered, budget):
		_add(line, LOWERED, LOWERED, tile_rect)
		if budget:
			await budget.check()
	for line in await _joined(raised, budget):
		_add_raised(line, tile_rect)
		if budget:
			await budget.check()


## Notes which stretches of street are near each cell of the grid.
func _find_streets(budget: FrameBudget) -> void:
	for piece in _street._pieces:
		var road: Dictionary = _street._roads[piece[2]]
		if LaneLines.KINDS.has(road.kind):
			for cell in StreetObjects._cells(Rect2(piece[0], Vector2.ZERO).expand(piece[1]).grow(road.half + SidewalkMaker.WIDTH)):
				_streets.get_or_add(cell, []).append(piece)
		if budget:
			await budget.check()


## Lowers the curbs that a stretch of path crosses.
func _lower_at(a: Vector2, b: Vector2) -> void:
	var half := SidewalkMaker.WIDTH / 2.0
	var crossed := _crossed(a, b, half)
	if crossed.is_empty():
		return
	var along := (b - a).normalized() * 0.2
	var side := along.orthogonal().normalized() * half
	var outline := PackedVector2Array([a - along - side, b + along - side, b + along + side, a - along + side])
	for n in crossed:
		_low.get_or_add(n, []).append(outline)


## The streets whose edge a line `half` wide to each side touches. Most sidewalks run
## beside their street without doing so, and trying to cut each would take long.
func _crossed(a: Vector2, b: Vector2, half: float) -> Array[int]:
	var middle := (a + b) / 2.0
	var reach := a.distance_to(b) / 2.0 + half
	var nearest := {} # road number -> how near and how far its middle is, from three spots
	for cell in StreetObjects._cells(Rect2(a, Vector2.ZERO).expand(b)):
		for piece: Array in _streets.get(cell, []):
			var away := middle.distance_to(Geometry2D.get_closest_point_to_segment(middle, piece[0], piece[1]))
			if away < nearest.get(piece[2], INF):
				nearest[piece[2]] = away
	var found: Array[int] = []
	for n: int in nearest:
		var edge: float = _street._roads[n].half + OUT
		if absf(nearest[n] - edge) >= reach:
			continue
		# It is long enough to reach there, so see whether it goes that way.
		var points: PackedVector2Array = _street._roads[n].points
		var from := LaneLines._along(points, a).y
		var to := LaneLines._along(points, b).y
		if minf(nearest[n], minf(from, to)) - half < edge and maxf(nearest[n], maxf(from, to)) + half > edge:
			found.append(n)
	return found


## The edge of a street where no other road covers it.
func _edge_of(n: int, raised: Array[PackedVector2Array], lowered: Array[PackedVector2Array]) -> void:
	var road: Dictionary = _street._roads[n]
	var reach: float = road.half + OUT
	var lines: Array[PackedVector2Array] = []
	for outline in Geometry2D.offset_polyline(road.points, reach, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
		outline.append(outline[0])
		lines.append(outline)
	var bounds := WorldMap._bounds_of(road.points).grow(reach)
	for other in _street.roads_near(n, reach + WorldMap.ROAD_WIDTHS.motorway * WorldMap.SCALE / 2.0):
		if _street._roads[other].foot:
			continue
		for cover: Array in _cover_of(other):
			if bounds.intersects(cover[1]):
				lines = _without(lines, cover[0])
	for outline: PackedVector2Array in _low.get(n, []):
		var around := WorldMap._bounds_of(outline)
		var left: Array[PackedVector2Array] = []
		for line in lines:
			if not around.intersects(WorldMap._bounds_of(line)):
				left.append(line)
				continue
			var dips := Geometry2D.intersect_polyline_with_polygon(line, outline)
			if dips.is_empty():
				left.append(line)
				continue
			lowered.append_array(dips)
			left.append_array(Geometry2D.clip_polyline_with_polygon(line, outline))
		lines = left
	raised.append_array(lines)


static func _without(lines: Array[PackedVector2Array], cover: PackedVector2Array) -> Array[PackedVector2Array]:
	var left: Array[PackedVector2Array] = []
	for line in lines:
		left.append_array(Geometry2D.clip_polyline_with_polygon(line, cover))
	return left


## The ground a road takes, up to the middle of its curb: [outline, bounds] of each part.
func _cover_of(n: int) -> Array:
	if not _covers.has(n):
		var road: Dictionary = _street._roads[n]
		_covers[n] = LaneLines.strip(road.points, road.half + (0.0 if road.service else OUT), Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND).map(
				func(outline: PackedVector2Array) -> Array: return [outline, WorldMap._bounds_of(outline)])
	return _covers[n]


## Lines that meet end to end made into one, so that a curb goes on where the map
## cuts its street in two, and round the corner of a junction.
static func _joined(lines: Array[PackedVector2Array], budget: FrameBudget = null) -> Array[PackedVector2Array]:
	var ends := {} # cell -> numbers of the lines that end in it
	var chains: Array[PackedVector2Array] = []
	for line in lines:
		if budget:
			await budget.check()
		if LaneLines._length(line) < 0.1:
			continue
		# Until nothing more meets it.
		var found := 0
		while found >= 0:
			found = -1
			for end: Vector2 in [line[0], line[-1]]:
				for cell in _cells_near(end):
					for other: int in ends.get(cell, []):
						if end.distance_to(chains[other][0]) < JOINED or end.distance_to(chains[other][-1]) < JOINED:
							found = other
			if found >= 0 and line[0].distance_to(line[-1]) >= JOINED:
				var other := chains[found]
				for end: Vector2 in [other[0], other[-1]]:
					ends[_cell(end)].erase(found)
				chains[found] = PackedVector2Array()
				if minf(line[-1].distance_to(other[0]), line[-1].distance_to(other[-1])) >= JOINED:
					line.reverse()
				if line[-1].distance_to(other[0]) >= JOINED:
					other.reverse()
				# The two ends are the same point, but for rounding.
				line.remove_at(line.size() - 1)
				line.append_array(other)
			else:
				found = -1
		var number := chains.size()
		chains.append(line)
		if line[0].distance_to(line[-1]) >= JOINED:
			for end: Vector2 in [line[0], line[-1]]:
				ends.get_or_add(_cell(end), []).append(number)
	return chains.filter(func(line: PackedVector2Array) -> bool: return line.size() >= 2)


static func _cell(spot: Vector2) -> Vector2i:
	return Vector2i((spot / CELL).floor())


static func _cells_near(spot: Vector2) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var cell := _cell(spot + corner * JOINED)
		if not cells.has(cell):
			cells.append(cell)
	return cells


## A raised curb slopes down at its ends, unless it goes all the way round.
func _add_raised(line: PackedVector2Array, tile_rect: Rect2) -> void:
	if line[0].distance_to(line[-1]) < JOINED:
		line[-1] = line[0]
		_add(line, HEIGHT, HEIGHT, tile_rect)
		return
	var length := LaneLines._length(line)
	if length < SLOPE * 2.5:
		_add(line, LOWERED, LOWERED, tile_rect)
		return
	var first := LaneLines.part_of(line, 0.0, SLOPE)
	var last := LaneLines.part_of(line, length - SLOPE, length)
	_add(PackedVector2Array([first[0], first[-1]]), LOWERED, HEIGHT, tile_rect)
	_add(PackedVector2Array([last[0], last[-1]]), HEIGHT, LOWERED, tile_rect)
	_add(LaneLines.part_of(line, SLOPE, length - SLOPE), HEIGHT, HEIGHT, tile_rect)


func _add(line: PackedVector2Array, from: float, to: float, tile_rect: Rect2) -> void:
	if from != to: # short, so it stays whole, in the tile that has its middle
		if tile_rect.has_point((line[0] + line[1]) / 2.0):
			curbs.append({ "points": line, "from": from, "to": to })
		return
	if tile_rect.encloses(WorldMap._bounds_of(line)):
		curbs.append({ "points": line, "from": from, "to": to })
		return
	for piece in Geometry2D.intersect_polyline_with_polygon(line, WorldMap._rect_polygon(tile_rect)):
		if piece.size() >= 2:
			curbs.append({ "points": piece, "from": from, "to": to })


## Builds a curb's top, and its two sides if it stands up. UV is the place across and
## along it in world units.
static func build(builder: MeshBuilder, curb: Dictionary) -> void:
	var points: PackedVector2Array = curb.points
	var sides := LaneLines._sides(points)
	var along := 0.0
	var half := WIDTH / 2.0
	for i in range(1, points.size()):
		var next := along + points[i - 1].distance_to(points[i])
		var low: float = curb.from
		var high: float = curb.to
		var a := points[i - 1] - sides[i - 1] * half
		var b := points[i] - sides[i] * half
		var c := points[i] + sides[i] * half
		var d := points[i - 1] + sides[i - 1] * half
		_quad(builder, [Vector3(a.x, low, a.y), Vector3(b.x, high, b.y), Vector3(c.x, high, c.y), Vector3(d.x, low, d.y)],
				[Vector2(0, along), Vector2(0, next), Vector2(WIDTH, next), Vector2(WIDTH, along)], Vector3.UP)
		if maxf(low, high) > LOWERED:
			var out := Vector3(sides[i].x, 0, sides[i].y).normalized()
			_quad(builder, [Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, high, b.y), Vector3(a.x, low, a.y)],
					[Vector2(-high, along), Vector2(-high, next), Vector2(0, next), Vector2(0, along)], -out)
			_quad(builder, [Vector3(d.x, low, d.y), Vector3(c.x, high, c.y), Vector3(c.x, 0, c.y), Vector3(d.x, 0, d.y)],
					[Vector2(WIDTH, along), Vector2(WIDTH, next), Vector2(WIDTH + high, next), Vector2(WIDTH + high, along)], out)
		along = next


static func _quad(builder: MeshBuilder, corners: Array, places: Array, normal: Vector3) -> void:
	for k: int in [0, 1, 2, 0, 2, 3]:
		builder.vertices.append(corners[k])
		builder.normals.append(normal)
		builder.colors.append(Color.WHITE)
		builder.uvs.append(places[k])
		builder.uv2s.append(Vector2.ZERO)
