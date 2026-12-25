class_name Waters
extends RefCounted
## Rivers, lakes and streams as they lie in the land.
##
## The map gives water as outlines (rivers, lakes, ponds) and as lines (streams, ditches,
## and some canals and rivers). The heights of the land are too coarse to show a creek,
## and for a river they give the top of the water. So water is cut out of the ground: the
## ground of a chunk has a hole where water is (cut_ground()), a bank goes down from the
## hole's edge, and the water lies a little lower than the land around it (level_at()).
##
## "Deep" water stops people: rivers, lakes and canals. "Shallow" water can be waded:
## streams and ditches, whose bed people stand on (bed_at()).
##
## A world without heights is level and its ground is one big plane, which cannot have
## holes. Water lies flat on it there, as it always did.

## How far below the land the top of deep water lies, and that of a stream. World units.
const DROP := 0.6
const STREAM_DROP := 0.45
## How deep a stream is, which people wade, and how deep the bed of deep water is drawn.
const WADE := 0.35
const DEPTH := 1.1
## How far in from its edge a bank reaches the bed: of deep water, and of a stream.
const BANK := 1.3
const STREAM_BANK := 0.6
## A river's middle line says which way its water flows this far to either side.
const FLOW_REACH := 60.0
## Edges of the shore are tested in pieces no longer than this.
const SHORE_STEP := 3.0
## How far around a spot the land is looked at for the lowest place: the water's level.
const DEEP_RINGS: Array[float] = [8.0, 20.0]
## The level of deep water is worked out at places this far apart, and smooth between them.
const LEVEL_STEP := 16.0
const STREAM_RING := 2.2
## The colors of a bank from its top to the bed, as tints of the ground's picture.
const BANK_TOP := Color("56603f")
const MUD := Color("4b4234")
const BED := Color("2f2c26")

var _world: WeakRef
## Chunk -> { "deep": outlines, "shallow": outlines, "boxes": their bounds }.
var _shapes := {}
var _shapes_for_now := {}
## Chunk -> the edges of its water that are shore: [from, to, into the water] in threes.
var _shores := {}
var _shores_for_now := {}
## Place on the lattice of LEVEL_STEP -> the level of deep water there.
var _levels := {}


func _init(world: WorldMap) -> void:
	_world = weakref(world)


## What was worked out before all the tiles around were read may have changed.
func forget_unsettled() -> void:
	_shapes_for_now.clear()
	_shores_for_now.clear()
	# Near the edge of the tiles read so far the land was guessed.
	_levels.clear()


## True where water is sunk into the land. False in a level world.
func sunk() -> bool:
	return not (_world.get_ref() as WorldMap).ground.is_level()


## The water of a chunk as outlines, none overlapping another:
## { "deep": [...], "shallow": [...] }.
func shapes_in(chunk: Vector2i) -> Dictionary:
	if _shapes.has(chunk):
		return _shapes[chunk]
	if _shapes_for_now.has(chunk):
		return _shapes_for_now[chunk]
	var world: WorldMap = _world.get_ref()
	var box := WorldMap._rect_polygon(WorldMap.chunk_rect(chunk))
	var deep: Array[PackedVector2Array] = []
	for area: Dictionary in world.areas_in(chunk):
		if area.kind == "water":
			deep.append(area.polygon)
	var strips_deep: Array[PackedVector2Array] = []
	var strips: Array[PackedVector2Array] = []
	for stream: Dictionary in world.streams_in(chunk):
		for outline in Geometry2D.offset_polyline(stream.points, stream.width / 2.0, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
			if not Geometry2D.is_polygon_clockwise(outline):
				_join_in(strips_deep if stream.deep else strips, outline)
	# A canal that is a line is cut to the chunk and kept out of the lakes it runs into.
	for strip in strips_deep:
		var parts := Geometry2D.intersect_polygons(strip, box)
		for area in deep.duplicate():
			parts = _without(parts, area)
		deep.append_array(parts)
	var shallow: Array[PackedVector2Array] = []
	if not strips.is_empty():
		# Under a road or a path a stream runs in a pipe, unless a bridge is there.
		var roads: Array[PackedVector2Array] = []
		var near := WorldMap.chunk_rect(chunk).grow(16.0)
		for at in WorldMap.chunks_in(near):
			for road: Dictionary in world.roads_in(at):
				if road.get("bridge", -1) < 0 and road.made != "porch":
					for outline in Geometry2D.offset_polyline(road.points, road.width / 2.0 + 0.4, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
						if not Geometry2D.is_polygon_clockwise(outline):
							roads.append(outline)
		for strip in strips:
			var parts := Geometry2D.intersect_polygons(strip, box)
			for other in deep + roads:
				if not parts.is_empty() and WorldMap._bounds_of(other).intersects(WorldMap._bounds_of(strip)):
					parts = _without(parts, other)
			shallow.append_array(parts)
	var tidy := func(outlines: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
		return outlines.filter(func(outline: PackedVector2Array) -> bool: return outline.size() >= 3 and not Geometry2D.is_polygon_clockwise(outline) and WorldMap._area(outline) > 0.3)
	var shapes := { "deep": tidy.call(deep), "shallow": tidy.call(shallow) }
	shapes.boxes = (shapes.deep + shapes.shallow).map(WorldMap._bounds_of)
	(_shapes if world._settled(chunk) else _shapes_for_now)[chunk] = shapes
	return shapes


## Adds an outline to a list, as one with those it overlaps.
static func _join_in(outlines: Array[PackedVector2Array], outline: PackedVector2Array) -> void:
	var i := 0
	while i < outlines.size():
		var merged := Geometry2D.merge_polygons(outlines[i], outline)
		var whole := merged.filter(func(part: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(part))
		if whole.size() == 1:
			outline = whole[0]
			outlines.remove_at(i)
			i = 0
		else:
			i += 1
	outlines.append(outline)


## Outlines with a shape taken out of them. Where that would leave a ring, the outline is
## halved first, as WorldMap._cut_out() does.
static func _without(outlines: Array[PackedVector2Array], shape: PackedVector2Array) -> Array[PackedVector2Array]:
	return WorldMap._cut_out(outlines, shape)


## True in water of any kind, or within `margin` of it.
func wet_at(spot: Vector2, margin := 0.0) -> bool:
	for chunk in WorldMap.chunks_in(Rect2(spot, Vector2.ZERO).grow(margin)):
		var shapes := shapes_in(chunk)
		var all: Array = shapes.deep + shapes.shallow
		for i in all.size():
			if not (shapes.boxes[i] as Rect2).grow(margin).has_point(spot):
				continue
			if Geometry2D.is_point_in_polygon(spot, all[i]) or (margin > 0.0 and WorldMap._distance_to_outline(spot, all[i]) < margin):
				return true
	return false


## True in a river or a lake that the map has as an outline. Unlike wet_at() this works
## nothing out, for the far view, which asks about hundreds of chunks.
func in_outline(spot: Vector2) -> bool:
	for area: Dictionary in (_world.get_ref() as WorldMap).areas_in(WorldMap.chunk_of(spot)):
		if area.kind == "water" and Geometry2D.is_point_in_polygon(spot, area.polygon):
			return true
	return false


## True in a stream or a ditch, or within `margin` of one.
func in_stream(spot: Vector2, margin := 0.0) -> bool:
	for chunk in WorldMap.chunks_in(Rect2(spot, Vector2.ZERO).grow(margin)):
		for outline: PackedVector2Array in shapes_in(chunk).shallow:
			if Geometry2D.is_point_in_polygon(spot, outline) or (margin > 0.0 and WorldMap._distance_to_outline(spot, outline) < margin):
				return true
	return false


## How high the top of the water is at a spot: a little below the lowest land around it.
## It only depends on the place, so that water meets across the edges of chunks.
func level_at(spot: Vector2, deep: bool) -> float:
	var world: WorldMap = _world.get_ref()
	var ground := world.ground
	if ground.is_level():
		return 0.0
	if deep:
		var at := spot / LEVEL_STEP
		var cell := at.floor()
		var share := at - cell
		var north := lerpf(_level_on(Vector2i(cell)), _level_on(Vector2i(cell) + Vector2i(1, 0)), share.x)
		var south := lerpf(_level_on(Vector2i(cell) + Vector2i(0, 1)), _level_on(Vector2i(cell) + Vector2i(1, 1)), share.x)
		return lerpf(north, south, share.y)
	var lowest := ground.at(spot)
	for i in 8:
		lowest = minf(lowest, ground.at(spot + Vector2.from_angle(i * TAU / 8.0) * STREAM_RING))
	return lowest - STREAM_DROP


## The level of deep water at a place on the lattice. The heights of the land are of the
## water's top in a river or a lake, and of the bank a few meters on, so the lowest of
## them around a place is the water.
func _level_on(node: Vector2i) -> float:
	if _levels.has(node):
		return _levels[node]
	var ground := (_world.get_ref() as WorldMap).ground
	var spot := Vector2(node) * LEVEL_STEP
	var lowest := ground.rough_at(spot)
	for ring in DEEP_RINGS:
		for i in 6:
			lowest = minf(lowest, ground.rough_at(spot + Vector2.from_angle(i * TAU / 6.0 + ring) * ring))
	_levels[node] = lowest - DROP
	return lowest - DROP


## The edges of a chunk's water where it meets land: [from, to, the way into the water,
## 1 for deep water and 0 for shallow] in fours. Edges that only part one piece of water
## from the next, as at the side of a chunk, are left out.
func shores_in(chunk: Vector2i) -> Array:
	if _shores.has(chunk):
		return _shores[chunk]
	if _shores_for_now.has(chunk):
		return _shores_for_now[chunk]
	var world: WorldMap = _world.get_ref()
	var shapes := shapes_in(chunk)
	var shores := []
	for deep in [true, false]:
		for outline: PackedVector2Array in shapes.deep if deep else shapes.shallow:
			for i in outline.size():
				var a := outline[i]
				var b := outline[(i + 1) % outline.size()]
				var far := a.distance_to(b)
				if far < 0.01:
					continue
				var inward := (b - a).orthogonal().normalized()
				if not Geometry2D.is_point_in_polygon((a + b) / 2.0 + inward * 0.03, outline):
					inward = -inward
				var steps := ceili(far / SHORE_STEP)
				for step in steps:
					var from := a.lerp(b, float(step) / steps)
					var to := a.lerp(b, float(step + 1) / steps)
					if not wet_at((from + to) / 2.0 - inward * 0.06):
						shores.append_array([from, to, inward, 1.0 if deep else 0.0])
	(_shores if world._settled(chunk) else _shores_for_now)[chunk] = shores
	return shores


## How high someone wading at a spot stands: on the bed of a stream, and up its bank near
## the edge. NAN where there is no stream.
func bed_at(spot: Vector2) -> float:
	var chunk := WorldMap.chunk_of(spot)
	var shapes := shapes_in(chunk)
	if shapes.shallow.is_empty() or not sunk():
		return NAN
	for outline: PackedVector2Array in shapes.shallow:
		if not Geometry2D.is_point_in_polygon(spot, outline):
			continue
		var from_shore := INF
		var shores := shores_in(chunk)
		for i in range(0, shores.size(), 4):
			if shores[i + 3] == 0.0:
				from_shore = minf(from_shore, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, shores[i], shores[i + 1])))
		var ground := (_world.get_ref() as WorldMap).ground
		return lerpf(ground.at(spot), level_at(spot, false) - WADE, smoothstep(0.0, STREAM_BANK, from_shore))
	return NAN


## The ground of a chunk, as Terrain.faces_of() gives it, with holes where water is.
func cut_ground(chunk: Vector2i, faces: PackedVector3Array) -> PackedVector3Array:
	var shapes := shapes_in(chunk)
	var all: Array = shapes.deep + shapes.shallow
	if all.is_empty():
		return faces
	var cut := PackedVector3Array()
	for first in range(0, faces.size(), 3):
		var a := faces[first]
		var b := faces[first + 1]
		var c := faces[first + 2]
		var flat := PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
		var box := WorldMap._bounds_of(flat)
		var hit := false
		for i in all.size():
			if (shapes.boxes[i] as Rect2).intersects(box):
				hit = true
				break
		if not hit:
			cut.append_array([a, b, c])
			continue
		var turned := Geometry2D.is_polygon_clockwise(flat)
		# The height anywhere on this triangle, from how it rises to the east and south.
		var normal := (b - a).cross(c - a)
		for piece in _dry(flat, all, shapes.boxes, 0):
			var corners := Geometry2D.triangulate_polygon(piece)
			for k in range(0, corners.size(), 3):
				var part := PackedVector2Array([piece[corners[k]], piece[corners[k + 1]], piece[corners[k + 2]]])
				if Geometry2D.is_polygon_clockwise(part) != turned:
					part.reverse()
				for point in part:
					var height := a.y if is_zero_approx(normal.y) else a.y - (normal.x * (point.x - a.x) + normal.z * (point.y - a.z)) / normal.y
					cut.append(Vector3(point.x, height, point.y))
	return cut


## What is left of a triangle outside every outline. A pond that lies wholly inside it
## would leave a ring, so the triangle is then quartered and each part tried again.
static func _dry(triangle: PackedVector2Array, outlines: Array, boxes: Array, depth: int) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = [triangle]
	var box := WorldMap._bounds_of(triangle)
	for i in outlines.size():
		if not (boxes[i] as Rect2).intersects(box):
			continue
		var left: Array[PackedVector2Array] = []
		for piece in pieces:
			var parts := Geometry2D.clip_polygons(piece, outlines[i])
			if parts.any(func(part: PackedVector2Array) -> bool: return Geometry2D.is_polygon_clockwise(part)):
				if depth >= 4:
					continue # a puddle smaller than a hand's width of ground
				var ab := (triangle[0] + triangle[1]) / 2.0
				var bc := (triangle[1] + triangle[2]) / 2.0
				var ca := (triangle[2] + triangle[0]) / 2.0
				var quartered: Array[PackedVector2Array] = []
				for small: PackedVector2Array in [PackedVector2Array([triangle[0], ab, ca]), PackedVector2Array([ab, triangle[1], bc]), PackedVector2Array([ca, bc, triangle[2]]), PackedVector2Array([ab, bc, ca])]:
					quartered.append_array(_dry(small, outlines, boxes, depth + 1))
				return quartered
			left.append_array(parts)
		pieces = left
	return pieces.filter(func(piece: PackedVector2Array) -> bool: return piece.size() >= 3)


## Outlines of land with the water taken out, for lawns and woods that reach over it.
func dry_land(chunk: Vector2i, outline: PackedVector2Array) -> Array[PackedVector2Array]:
	var shapes := shapes_in(chunk)
	var pieces: Array[PackedVector2Array] = [outline]
	if not sunk():
		return pieces
	var box := WorldMap._bounds_of(outline)
	var all: Array = shapes.deep + shapes.shallow
	for i in all.size():
		if (shapes.boxes[i] as Rect2).intersects(box):
			pieces = _without(pieces, all[i])
	return pieces


## Which way and how fast the water at a spot flows, as a vector no longer than 1.
func flow_at(chunk: Vector2i, spot: Vector2) -> Vector2:
	var world: WorldMap = _world.get_ref()
	var nearest := INF
	var flow := Vector2.ZERO
	for lines: Array in [world.streams_in(chunk), world.flows_in(chunk)]:
		for line: Dictionary in lines:
			var points: PackedVector2Array = line.points
			# A stream's line counts in the stream alone, and a river's middle line across it.
			var reach: float = line.width / 2.0 + 1.0 if line.has("width") else FLOW_REACH
			for i in range(1, points.size()):
				var away := spot.distance_squared_to(Geometry2D.get_closest_point_to_segment(spot, points[i - 1], points[i]))
				if away < nearest and away < reach * reach:
					nearest = away
					flow = (points[i] - points[i - 1]).normalized() * (1.0 if line.has("width") and not line.deep else 0.6)
	return flow


## Everything drawn of a chunk's water, and what is solid of it:
## { "water": the top of the water, "banks": banks and beds, "faces": triangles that
## stop bullets and falling bodies }. Each builder may be empty.
func build(chunk: Vector2i) -> Dictionary:
	var world: WorldMap = _world.get_ref()
	var shapes := shapes_in(chunk)
	var water := MeshBuilder.new()
	var banks := MeshBuilder.new()
	var faces := PackedVector3Array()
	var is_sunk := sunk()
	for deep in [true, false]:
		for outline: PackedVector2Array in shapes.deep if deep else shapes.shallow:
			var corners := Geometry2D.triangulate_polygon(outline)
			var levels := PackedFloat32Array()
			for point in outline:
				levels.append(level_at(point, deep))
			for index in corners:
				var point := outline[index]
				var flow := flow_at(chunk, point)
				water.vertices.append(Vector3(point.x, levels[index], point.y))
				water.normals.append(Vector3.UP)
				water.colors.append(Color(flow.x * 0.5 + 0.5, flow.y * 0.5 + 0.5, 1.0 if deep else 0.0))
				water.uvs.append(Vector2.ZERO)
			if not is_sunk:
				continue
			banks.color = BED
			var depth := DEPTH if deep else WADE
			for k in range(0, corners.size(), 3):
				var bed: Array[Vector3] = []
				for index: int in [corners[k], corners[k + 1], corners[k + 2]]:
					bed.append(Vector3(outline[index].x, levels[index] - depth, outline[index].y))
				# Wound as the ground's own triangles are, which face up.
				var normal := (bed[1] - bed[0]).cross(bed[2] - bed[0]).normalized()
				if normal.y > 0.0:
					bed.reverse()
				else:
					normal = -normal
				banks.add_triangle(bed[0], bed[1], bed[2], normal, Vector2.ZERO, Vector2.ZERO)
				# People stand on a stream's bed. Whatever falls into deep water stays on top.
				for corner in bed:
					faces.append(corner + Vector3.UP * (0.0 if not deep else depth))
	if is_sunk:
		var shores := shores_in(chunk)
		# Where each piece of bank begins, to close the gap between two at a bend.
		var begins := {}
		var feet_of := []
		for i in range(0, shores.size(), 4):
			var deep: bool = shores[i + 3] > 0.0
			var inward: Vector2 = shores[i + 2] * (BANK if deep else STREAM_BANK)
			var tops: Array[Vector3] = []
			var feet: Array[Vector3] = []
			for end: Vector2 in [shores[i], shores[i + 1]]:
				tops.append(Vector3(end.x, world.ground.at(end), end.y))
				# A little under the bed, so that no gap shows where the two meet.
				feet.append(Vector3(end.x + inward.x, level_at(end + inward, deep) - (DEPTH if deep else WADE) - 0.25, end.y + inward.y))
			_add_bank(banks, faces, [tops[0], tops[1], feet[1], tops[0], feet[1], feet[0]])
			begins[Vector2i((shores[i] as Vector2 * 20.0).round())] = feet_of.size()
			feet_of.append([tops[1], feet[0], feet[1]])
		for i in feet_of.size():
			var top: Vector3 = feet_of[i][0]
			var next: int = begins.get(Vector2i((Vector2(top.x, top.z) * 20.0).round()), -1)
			if next >= 0 and next != i and (feet_of[i][2] as Vector3).distance_to(feet_of[next][1]) > 0.02:
				_add_bank(banks, faces, [top, feet_of[i][2], feet_of[next][1]])
	return { "water": water, "banks": banks, "faces": faces }


## Triangles of bank: grass-green at the top of each and mud at its foot.
static func _add_bank(banks: MeshBuilder, faces: PackedVector3Array, corners: Array) -> void:
	for first in range(0, corners.size(), 3):
		var a: Vector3 = corners[first]
		var b: Vector3 = corners[first + 1]
		var c: Vector3 = corners[first + 2]
		var normal := (b - a).cross(c - a).normalized()
		# Wound as the ground's triangles are, which face up.
		if normal.y > 0.0:
			var swap := b
			b = c
			c = swap
		else:
			normal = -normal
		for corner in [a, b, c]:
			banks.vertices.append(corner)
			banks.normals.append(normal)
			# The tops of a bank are the highest of its corners.
			banks.colors.append(BANK_TOP if corner.y >= maxf(a.y, maxf(b.y, c.y)) - 0.05 else MUD)
			banks.uvs.append(Vector2.ZERO)
			banks.uv2s.append(Vector2.ZERO)
			faces.append(corner)
