class_name LaneLines
extends RefCounted
## The lines painted along streets, made up from how wide each street is drawn and
## whether the map says it is one-way. A tile at a time, and only for looks.
##
## 1. A two-way street has a yellow line down its middle: dashes on a side street,
##    and two solid lines on a bigger one.
## 2. Each way gets as many lanes as fit, with white dashes between them.
## 3. A one-way street has only the white dashes, and no yellow.
## 4. Alleys, driveways, car parks and tracks have none.
## 5. Lines stop short of crosswalks and of junctions with other streets, but run
##    on past driveways and alleys.
## 6. Where streets are drawn over each other, as where a ramp joins a highway or
##    under a bridge, only one keeps its lines there (see _outranks()).
##
## The colors are those of North America, wherever the street is.

const KINDS: Array[String] = ["motorway", "trunk", "primary", "secondary", "tertiary", "minor", "busway"]
## Two-way streets that get dashes down the middle, as cars may overtake there.
const DASHED_MIDDLE: Array[String] = ["minor"]
## The narrowest a lane may be. Real lanes are 2.7 to 3.7 m, but these streets are
## drawn a little narrow. World units.
const LANE := 2.5 * WorldMap.SCALE
const LINE_WIDTH := 0.3
## Between the middles of the two yellow lines.
const DOUBLE_GAP := 0.66
const DASH := 3.6
## From the start of one dash to the next.
const DASH_STEP := 10.0
## How far lines stay from a crosswalk's paint and from the street they meet.
const CROSSING_GAP := 1.0
const JUNCTION_GAP := 1.0
## What is left of a line between two things it stops for has to be this long.
const SHORTEST := 4.0
## How far a junction or crosswalk may be from the middle of its street.
const ON_STREET := 1.3

## Results: { "points", "yellow", "solid" }, whole within the tile.
var lines: Array[Dictionary] = []

var _street: StreetObjects
## Road number -> the outlines of what it covers, once asked for.
var _covers := {}


## Works out the lines of one tile from the roads, junctions and crosswalks that
## StreetObjects found in it.
func make(street: StreetObjects, tile_rect: Rect2, budget: FrameBudget = null) -> void:
	_street = street
	var tile_polygon := WorldMap._rect_polygon(tile_rect)
	for n in street._roads.size():
		var road: Dictionary = street._roads[n]
		if not KINDS.has(road.kind) or road.points.size() < 2 or not tile_rect.intersects(WorldMap._bounds_of(road.points).grow(1.0)):
			continue
		var stretches := _open_stretches(n)
		var over := _drawn_over(n)
		for line in lines_across(road.half * 2.0, road.oneway != 0, DASHED_MIDDLE.has(road.kind)):
			var pieces: Array[PackedVector2Array] = []
			for stretch in stretches:
				pieces.append_array(Geometry2D.intersect_polyline_with_polygon(beside(stretch, line.offset), tile_polygon))
			for cover in over:
				var left: Array[PackedVector2Array] = []
				for piece in pieces:
					left.append_array(Geometry2D.clip_polyline_with_polygon(piece, cover))
				pieces = left
			for piece in pieces:
				var length := _length(piece)
				if length < SHORTEST:
					continue
				if line.solid:
					lines.append({ "points": piece, "yellow": line.yellow, "solid": true })
					continue
				# Half a gap at each end, so dashes go on evenly where the map cuts a
				# street in two.
				var count := maxi(1, roundi(length / DASH_STEP))
				for i in count:
					var middle := (i + 0.5) * length / count
					lines.append({ "points": part_of(piece, middle - DASH / 2.0, middle + DASH / 2.0), "yellow": line.yellow, "solid": false })
		if budget:
			await budget.check()


## The lines side by side on a street: { "offset": from its middle, "yellow", "solid" }.
static func lines_across(width: float, oneway: bool, dashed_middle: bool) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	# As many as fit, but a two-way street has the same number each way.
	var lanes := maxi(1, floori(width / LANE + 0.001)) if oneway else 2 * maxi(1, floori(width / 2.0 / LANE + 0.001))
	for i in range(1, lanes):
		if oneway or i * 2 != lanes:
			found.append({ "offset": width * (float(i) / lanes - 0.5), "yellow": false, "solid": false })
		elif dashed_middle:
			found.append({ "offset": 0.0, "yellow": true, "solid": false })
		else:
			for side: float in [-0.5, 0.5]:
				found.append({ "offset": DOUBLE_GAP * side, "yellow": true, "solid": true })
	return found


## The parts of a street's middle between its junctions and crosswalks.
func _open_stretches(n: int) -> Array[PackedVector2Array]:
	var road: Dictionary = _street._roads[n]
	var points: PackedVector2Array = road.points
	var total := _length(points)
	var closed: Array[Vector2] = [] # from and to, along the street
	var bounds := WorldMap._bounds_of(points).grow(ON_STREET)
	for cell in StreetObjects._cells(bounds):
		for junction: Dictionary in _street._junctions.get(cell, []):
			if junction.streets < 3 or not bounds.has_point(junction.at):
				continue
			var on := _along(points, junction.at)
			if on.y > ON_STREET:
				continue
			for arm: Dictionary in junction.arms:
				if not is_same(arm.road, road):
					continue
				var reach := _street.widest_across(junction, arm)
				if reach == 0.0:
					continue # nothing crosses here, a street only splits
				reach += JUNCTION_GAP
				# One that ends where it began is there twice.
				var at := on.x
				if points[0].distance_to(points[-1]) < ON_STREET and minf(at, total - at) < ON_STREET:
					at = 0.0 if arm.forward > 0 else total
				closed.append(Vector2(at, at + reach) if arm.forward > 0 else Vector2(at - reach, at))
	for crossing in _street.crossings:
		if not bounds.has_point(crossing.at):
			continue
		var on := _along(points, crossing.at)
		var reach := StreetObjects.CROSSING_DEPTH / 2.0 + CROSSING_GAP
		if on.y < ON_STREET:
			closed.append(Vector2(on.x - reach, on.x + reach))
	for end in 2:
		if _is_dead_end(points[-end], n):
			closed.append(Vector2(total - road.half, total) if end else Vector2(0.0, road.half))
	closed.sort()
	var open: Array[PackedVector2Array] = []
	var from := 0.0
	for gap in closed + [Vector2(total, total)]:
		if gap.x - from >= SHORTEST:
			open.append(part_of(points, from, minf(gap.x, total)))
		from = maxf(from, gap.y)
	return open


## True where a street ends and nothing for cars goes on.
func _is_dead_end(spot: Vector2, road: int) -> bool:
	var touching := 0
	for n in _street._pieces_near(spot, 1.0):
		var piece: Array = _street._pieces[n]
		if not _street._roads[piece[2]].foot and spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, piece[0], piece[1])) < 0.6:
			if piece[2] != road:
				return false
			touching = maxi(touching, int(spot.distance_to(piece[0]) < 0.6) + int(spot.distance_to(piece[1]) < 0.6))
	return touching == 1


## What is covered by the streets whose lines are kept where road number `n` is drawn
## over or under them.
func _drawn_over(n: int) -> Array[PackedVector2Array]:
	var road: Dictionary = _street._roads[n]
	var near := {}
	for i in range(1, road.points.size()):
		var reach := Rect2(road.points[i - 1], Vector2.ZERO).expand(road.points[i]).grow(road.half + WorldMap.ROAD_WIDTHS.motorway * WorldMap.SCALE / 2.0)
		for cell in StreetObjects._cells(reach):
			for other: int in _street._grid.get(cell, []):
				near[_street._pieces[other][2]] = true
	var bounds := WorldMap._bounds_of(road.points).grow(road.half)
	var found: Array[PackedVector2Array] = []
	for other: int in near:
		if other != n and KINDS.has(_street._roads[other].kind) and _outranks(other, n):
			for cover in _cover_of(other):
				if bounds.intersects(WorldMap._bounds_of(cover)):
					found.append(cover)
	return found


## Which of two streets keeps its lines where both are drawn: the one on a bridge,
## or not in a tunnel, then the bigger, then the two-way one.
func _outranks(a: int, b: int) -> bool:
	var weight := func(n: int) -> Array:
		var road: Dictionary = _street._roads[n]
		return [{ "bridge": 2, "tunnel": 0 }.get(road.level, 1), road.half, int(road.oneway == 0), -n]
	return weight.call(a) > weight.call(b)


func _cover_of(n: int) -> Array[PackedVector2Array]:
	if not _covers.has(n):
		_covers[n] = _strip(_street._roads[n].points, _street._roads[n].half)
	return _covers[n]


## The ground a street covers. Its ends are cut off square, so that one street
## going on as another does not count as lying over it.
static func _strip(points: PackedVector2Array, half: float) -> Array[PackedVector2Array]:
	var outlines := Geometry2D.offset_polyline(points, half, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)
	# One that goes round in a ring has a hole in it. Two halves have none.
	if points.size() > 2 and outlines.any(func(outline: PackedVector2Array) -> bool: return Geometry2D.is_polygon_clockwise(outline)):
		var middle := points.size() / 2
		return _strip(points.slice(0, middle + 1), half) + _strip(points.slice(middle), half)
	return outlines


## A line running beside another, to its right for a positive offset.
static func beside(points: PackedVector2Array, offset: float) -> PackedVector2Array:
	if offset == 0.0:
		return points
	var moved := PackedVector2Array()
	var sides := _sides(points)
	for i in points.size():
		moved.append(points[i] + sides[i] * offset)
	return moved


## For each point, the way to the right, longer at bends so that the sides of a line
## stay parallel.
static func _sides(points: PackedVector2Array) -> PackedVector2Array:
	var sides := PackedVector2Array()
	var last := points.size() - 1
	for i in points.size():
		var before := (points[maxi(i, 1)] - points[maxi(i, 1) - 1]).normalized()
		var after := (points[mini(i, last - 1) + 1] - points[mini(i, last - 1)]).normalized()
		var side := Vector2(-(before + after).y, (before + after).x).normalized()
		if side == Vector2.ZERO:
			side = Vector2(-before.y, before.x)
		sides.append(side * minf(1.0 / maxf(side.dot(Vector2(-before.y, before.x)), 0.01), 1.5))
	return sides


static func _length(points: PackedVector2Array) -> float:
	var length := 0.0
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	return length


## How far along a line the nearest point to `spot` is, and how far off that is.
static func _along(points: PackedVector2Array, spot: Vector2) -> Vector2:
	var best := Vector2(0.0, INF)
	var before := 0.0
	for i in range(1, points.size()):
		var on := Geometry2D.get_closest_point_to_segment(spot, points[i - 1], points[i])
		if on.distance_to(spot) < best.y:
			best = Vector2(before + points[i - 1].distance_to(on), on.distance_to(spot))
		before += points[i - 1].distance_to(points[i])
	return best


## The part of a line between two distances along it.
static func part_of(points: PackedVector2Array, from: float, to: float) -> PackedVector2Array:
	var part := PackedVector2Array()
	var before := 0.0
	for i in range(1, points.size()):
		var length := points[i - 1].distance_to(points[i])
		if length > 0.0 and before + length > from and before < to:
			if part.is_empty():
				part.append(points[i - 1].lerp(points[i], maxf(0.0, from - before) / length))
			part.append(points[i - 1].lerp(points[i], minf(1.0, (to - before) / length)))
		before += length
	return part


## Paints a line for road_paint.gdshader, which wants what
## StreetObjects._paint_line() gives it. This one can bend.
static func paint(builder: MeshBuilder, line: Dictionary, height: float) -> void:
	var points: PackedVector2Array = line.points
	var half := LINE_WIDTH / 2.0
	var sides := _sides(points)
	var length := _length(points)
	# Solid lines are cut at the edges of chunks, where paint must not look worn off.
	var size := Vector2(half, length / 2.0 + (10.0 if line.solid else 0.0))
	builder.color = Color(fposmod(points[0].x * 0.37 + points[0].y * 0.71, 1.0), 1.0 if line.yellow else 0.0, 0)
	var along := -length / 2.0
	for i in range(1, points.size()):
		var next := along + points[i - 1].distance_to(points[i])
		var corners := [points[i - 1] - sides[i - 1] * half, points[i] - sides[i] * half, points[i] + sides[i] * half, points[i - 1] + sides[i - 1] * half]
		var places := [Vector2(-half, along), Vector2(-half, next), Vector2(half, next), Vector2(half, along)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			builder.vertices.append(Vector3(corners[k].x, height, corners[k].y))
			builder.normals.append(Vector3.UP)
			builder.colors.append(builder.color)
			builder.uvs.append(places[k])
			builder.uv2s.append(size)
		along = next
