class_name SidewalkSlabs
extends RefCounted
## Cuts sidewalks into the pieces that are drawn. Joints run straight across the
## sidewalk, slabs are square or nearly so, a corner is one slab of its own, and no
## piece lies over another: where two sidewalks meet, the one laid later stops at the
## side of the first.

## Turns sharper than this make a corner. Gentler ones are shared out over the slabs.
const CORNER := deg_to_rad(28.0)
## Sharper than this, the way back would lie beside the way there.
const SHARPEST := deg_to_rad(130.0)
## How far a corner reaches from its middle: just past a square one's.
const BLUNT := HALF * 1.45
## Slabs drawn as one piece where they are in a straight line.
const SLABS_AT_ONCE := 8
## Overlaps smaller than this are only rounding.
const SPECK := 0.03
const WIDTH := SidewalkMaker.WIDTH
const HALF := WIDTH / 2.0

## Results: { "outline", "uvs", "tag", "bounds", "made" }. A UV holds the place across
## the sidewalk, from -1 to 1, and the distance along it, in which a slab is always
## WIDTH long. `tag` differs from one sidewalk to the next.
var pieces: Array[Dictionary] = []

var _grid := {}


## Lays sidewalks as SidewalkMaker.chains has them, the first ones whole.
func lay(chains: Array[Dictionary], budget: FrameBudget = null) -> void:
	for i in chains.size():
		var line := _start_clear(_start_clear(chains[i].line))
		if line.size() > 1:
			_lay_line(line, float(i % 97), chains[i].made)
		if budget:
			await budget.check()


## Adds a piece to a mesh.
static func draw(builder: MeshBuilder, piece: Dictionary) -> void:
	var across := PackedVector2Array()
	var along := PackedVector2Array()
	for uv: Vector2 in piece.uvs:
		across.append(Vector2(uv.x, HALF))
		along.append(Vector2(uv.y, piece.tag))
	builder.add_flat_textured(piece.outline, 0.0, across, along)


## The pieces left once made-up sidewalks make way for a building.
static func cut_away(from: Array, outline: PackedVector2Array, rect: Rect2) -> Array:
	var left := []
	var around := Geometry2D.offset_polygon(outline, SidewalkMaker.WALL_GAP)
	for piece: Dictionary in from:
		if piece.made and piece.bounds.intersects(rect.grow(SidewalkMaker.WALL_GAP)):
			left.append_array(_cut(piece, around))
		else:
			left.append(piece)
	return left


func _lay_line(line: PackedVector2Array, tag: float, made: bool) -> void:
	var points := PackedVector2Array([line[0]])
	for i in range(1, line.size() - 1):
		if minf(line[i].distance_to(points[-1]), line[i].distance_to(line[-1])) > HALF * 0.6:
			points.append(line[i])
	points.append(line[-1])
	var run := PackedVector2Array([points[0]])
	var along := 0.0
	for i in range(1, points.size()):
		if i == points.size() - 1:
			run.append(points[i])
			_lay_run(run, along, tag, made)
			break
		var before := (points[i] - points[i - 1]).normalized()
		var after := (points[i + 1] - points[i]).normalized()
		var turn := before.angle_to(after)
		if absf(turn) < CORNER:
			run.append(points[i])
			continue
		if absf(turn) > SHARPEST:
			run.append(points[i])
			along = _lay_run(run, along, tag, made)
			run = PackedVector2Array([points[i]])
			continue
		# The inner sides meet this far from the middle of the corner.
		var cut := HALF * tan(absf(turn) / 2.0)
		var from := points[i] - before * minf(cut, points[i].distance_to(points[i - 1]) * 0.9)
		if run.size() > 1 or run[0].distance_to(from) > 0.05:
			run.append(from)
			along = _lay_run(run, along, tag, made)
		along = _lay_corner(points[i], before, after, cut, along, tag, made)
		run = PackedVector2Array([points[i] + after * minf(cut, points[i].distance_to(points[i + 1]) * 0.9)])


## One slab that fills a corner: a square where it turns at a right angle.
func _lay_corner(at: Vector2, before: Vector2, after: Vector2, cut: float, along: float, tag: float, made: bool) -> float:
	var outer := signf(before.angle_to(after)) * -1.0
	var side_in := before.rotated(PI / 2.0) * outer * HALF
	var side_out := after.rotated(PI / 2.0) * outer * HALF
	var outline := PackedVector2Array([at - before * cut - side_in, at - before * cut + side_in, at + after * cut + side_out])
	var tip := (side_in + side_out) / (1.0 + side_in.dot(side_out) / (HALF * HALF))
	if tip.length() < BLUNT:
		outline.insert(2, at + tip)
	else:
		# A sharp corner would run out into a spike, so its tip is cut off.
		var blunt := at + tip.normalized() * BLUNT
		var aside := tip.orthogonal().normalized() * (tip.length() - BLUNT) * HALF / sqrt(tip.length_squared() - HALF * HALF)
		if aside.dot(before) > 0.0:
			aside = -aside
		outline.insert(2, blunt + aside)
		outline.insert(3, blunt - aside)
	# Its texture stays inside one slab, so that the only joints are those around it.
	var middle := WorldMap._bounds_of(outline).get_center()
	var size := HALF
	for corner in outline:
		size = maxf(size, maxf(absf((corner - middle).dot(before)), absf((corner - middle).cross(before))))
	var uvs := PackedVector2Array()
	for corner in outline:
		uvs.append(Vector2((corner - middle).cross(before) / size * 0.97, along + WIDTH * (0.5 + (corner - middle).dot(before) / size * 0.48)))
	_add(outline, uvs, tag, made)
	return along + WIDTH


## Slabs along a line without corners. They all have the same length, so that the
## last one is whole too. Returns how far along the next slab starts.
func _lay_run(line: PackedVector2Array, along: float, tag: float, made: bool) -> float:
	var ends := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		ends.append(ends[-1] + line[i - 1].distance_to(line[i]))
	var length := ends[-1]
	if length < 0.05:
		return along
	var count := maxi(1, roundi(length / WIDTH))
	var step := length / count
	var first := (line[1] - line[0]).normalized()
	var last := (line[-1] - line[-2]).normalized()
	var middle := line[0]
	var side := first.orthogonal() * HALF
	var n := 0
	var piece := 1 # the piece of line that the joint is on
	while n < count:
		while piece < line.size() - 1 and ends[piece] <= n * step:
			piece += 1
		# As many slabs as fit before the next bend is felt, or one.
		var straight := floori((ends[piece] - HALF) / step) - n if piece < line.size() - 1 else count - n
		if absf(side.dot((line[piece] - line[piece - 1]).normalized())) > 0.002:
			straight = 1
		var to := n + clampi(straight, 1, SLABS_AT_ONCE)
		var next_middle := _point_at(line, ends, to * step)
		var way := last
		if to < count:
			way = (_point_at(line, ends, to * step + HALF) - _point_at(line, ends, to * step - HALF)).normalized()
		var next_side := way.orthogonal() * HALF
		_add(PackedVector2Array([middle - side, middle + side, next_middle + next_side, next_middle - next_side]),
				PackedVector2Array([Vector2(-1, along + n * WIDTH), Vector2(1, along + n * WIDTH), Vector2(1, along + to * WIDTH), Vector2(-1, along + to * WIDTH)]), tag, made)
		middle = next_middle
		side = next_side
		n = to
	return along + count * WIDTH


static func _point_at(line: PackedVector2Array, ends: PackedFloat32Array, along: float) -> Vector2:
	for i in range(1, line.size()):
		if along <= ends[i] or i == line.size() - 1:
			return line[i - 1].lerp(line[i], clampf(inverse_lerp(ends[i - 1], ends[i], along), 0.0, 1.0))
	return line[-1]


## Takes a line that ends on a sidewalk already laid back to that one's side, so its
## slabs start there. Returns it turned round, for doing the other end.
func _start_clear(line: PackedVector2Array) -> PackedVector2Array:
	line = line.duplicate()
	var way := Vector2.ZERO
	var clear := 0.0
	while line.size() > 1:
		var length := line[0].distance_to(line[1])
		way = (line[1] - line[0]) / maxf(length, 0.001)
		var side := way.orthogonal() * (HALF - 0.1)
		clear = INF
		for from: Vector2 in [line[0] - side, line[0], line[0] + side]:
			clear = minf(clear, _way_off(from, way, length))
		if clear < length - 0.05:
			break
		# All of this part lies on it.
		line.remove_at(0)
	if line.size() > 1:
		line[0] += way * clear
	line.reverse()
	return line


## How far a spot has to go to leave what is laid already.
func _way_off(from: Vector2, way: Vector2, most: float) -> float:
	var clear := 0.0
	var moved := true
	while moved and clear < most:
		moved = false
		var spot := from + way * (clear + 0.02)
		for piece in _near(Rect2(spot, Vector2.ZERO)):
			if not Geometry2D.is_point_in_polygon(spot, piece.outline):
				continue
			for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([spot, spot + way * WIDTH * 12.0]), piece.outline):
				for end in part:
					if (end - from).dot(way) > clear + 0.001:
						clear = (end - from).dot(way)
						moved = true
	return minf(clear, most)


func _near(rect: Rect2) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var seen := {}
	for number in SidewalkMaker._near(_grid, rect):
		if not seen.has(number) and pieces[number].bounds.grow(0.01).intersects(rect, true):
			seen[number] = true
			found.append(pieces[number])
	return found


## Adds what is left of a piece beside those laid before.
func _add(outline: PackedVector2Array, uvs: PackedVector2Array, tag: float, made: bool) -> void:
	var piece := { "outline": outline, "uvs": uvs, "tag": tag, "bounds": WorldMap._bounds_of(outline), "made": made }
	var left: Array = [piece]
	for other in _near(piece.bounds):
		var shared := 0.0
		for part in Geometry2D.intersect_polygons(outline, other.outline):
			shared += WorldMap._area(part)
		if shared < SPECK:
			continue
		var cut := []
		for some: Dictionary in left:
			cut.append_array(_cut(some, [other.outline]))
		left = cut
	for some: Dictionary in left:
		SidewalkMaker._file(_grid, pieces.size(), some.bounds.position, some.bounds.end)
		pieces.append(some)


## A piece without the parts inside some outlines.
static func _cut(piece: Dictionary, outlines: Array[PackedVector2Array]) -> Array[Dictionary]:
	var left: Array[PackedVector2Array] = [piece.outline]
	for outline in outlines:
		left = WorldMap._cut_out(left, outline)
	var found: Array[Dictionary] = []
	for part in left:
		if WorldMap._area(part) < SPECK:
			continue
		var uvs := PackedVector2Array()
		for corner in part:
			uvs.append(_uv_at(piece, corner))
		found.append({ "outline": part, "uvs": uvs, "tag": piece.tag, "bounds": WorldMap._bounds_of(part), "made": piece.made })
	return found


## The UV at a spot in a piece, from the triangle it is in or nearest to.
static func _uv_at(piece: Dictionary, spot: Vector2) -> Vector2:
	var best := -INF
	var found := Vector2.ZERO
	var triangles := Geometry2D.triangulate_polygon(piece.outline)
	for i in range(0, triangles.size(), 3):
		var a: Vector2 = piece.outline[triangles[i]]
		var b: Vector2 = piece.outline[triangles[i + 1]]
		var c: Vector2 = piece.outline[triangles[i + 2]]
		var whole := (b - a).cross(c - a)
		if absf(whole) < 0.0001:
			continue
		var to_b := (spot - a).cross(c - a) / whole
		var to_c := (b - a).cross(spot - a) / whole
		var inside := minf(minf(to_b, to_c), 1.0 - to_b - to_c)
		if inside > best:
			best = inside
			var uvs: PackedVector2Array = piece.uvs
			found = uvs[triangles[i]] * (1.0 - to_b - to_c) + uvs[triangles[i + 1]] * to_b + uvs[triangles[i + 2]] * to_c
	return found
