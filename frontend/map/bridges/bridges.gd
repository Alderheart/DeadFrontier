class_name Bridges
extends RefCounted
## Every bridge of the map: where its deck runs and how high it is.
##
## A bridge is a stretch of road or path that the map marks as one, or that crosses a
## river or a lake. Its deck is a straight line in height between the land at its two ends,
## and level from side to side, so the valley under it stays as the land is. Roads, paint
## and curbs are laid on the deck (Terrain.drape() with `decks`), and people, cars and
## whatever stands there take their height from it (deck_at()).
##
## Map tiles cut a bridge where they meet. The halves are put together again as their
## tiles are read, and until then the end at a tile's edge is `open`: the land there is
## the bottom of the valley, not an end to span from. WorldMap.tiles_needed() has a chunk
## wait for the tile past an open end.

## A road that crosses water without being marked as a bridge is one from this far before
## the water to this far after it. World units.
const BANK := 4.0
## Ends of two halves this close together are one place.
const JOIN := 2.0
## The deck is this much wider than its road on each side, for the barrier or railing.
const SHOULDER := 0.55
## Someone this far under a deck, or lower, is on the ground below it and not on the
## bridge. World units.
const HEADROOM := 1.6

var _world: WeakRef
## Each { "points", "width": of its road, "half": of its deck, "kind", "footpath",
## "open": [at its start, at its end], "into": the span it became part of or -1, "key" }.
var _spans: Array[Dictionary] = []
## Chunk -> the spans that reach into it.
var _by_chunk := {}
## Span -> [height at its start, at its end], once worked out.
var _ends := {}
## Span -> its stretches, each { "a", "b", "from", "to": how far along the bridge its ends are }.
var _stretches := {}


func _init(world: WorldMap) -> void:
	_world = weakref(world)


## Takes in a stretch of bridge that lies in one map tile, and returns its number. One
## whose end is on the tile's edge is joined to the rest of it, if that has been read.
## `key` names the place, for what is made up about the bridge (see PlaceSeed).
func add(points: PackedVector2Array, width: float, kind: String, footpath: bool, tile_rect: Rect2, key: int) -> int:
	var open := [_on_edge(points[0], tile_rect), _on_edge(points[-1], tile_rect)]
	var span := { "points": points, "width": width, "half": width / 2.0 + SHOULDER, "kind": kind, "footpath": footpath, "open": open, "into": -1, "key": key }
	var id := _spans.size()
	_spans.append(span)
	# It can be the middle that two halves were waiting for, so look again after each join.
	var joined := true
	while joined:
		joined = false
		for other_id in _spans.size():
			var other := _spans[other_id]
			if other_id == id or other.into >= 0 or other.kind != kind or other.width != width:
				continue
			if _join(other, _spans[id]):
				_spans[id].into = other_id
				_forget(other_id)
				id = other_id
				joined = true
				break
	_file(id)
	return id


## Puts `more` on the end of `span` where an open end of each is at the same place.
static func _join(span: Dictionary, more: Dictionary) -> bool:
	for mine in 2:
		for theirs in 2:
			if not span.open[mine] or not more.open[theirs]:
				continue
			var a: PackedVector2Array = span.points
			var b: PackedVector2Array = more.points
			if a[-1 if mine == 1 else 0].distance_to(b[-1 if theirs == 1 else 0]) > JOIN:
				continue
			# Both run so that `span` ends where `more` begins.
			if mine == 0:
				a.reverse()
				span.open.reverse()
			if theirs == 1:
				b = b.duplicate()
				b.reverse()
			a.append_array(b.slice(1))
			span.points = a
			span.open = [span.open[0], more.open[1 - theirs]]
			# The same whichever half was read first.
			span.key = mini(span.key, more.key)
			return true
	return false


static func _on_edge(point: Vector2, rect: Rect2) -> bool:
	return absf(point.x - rect.position.x) < 0.05 or absf(point.x - rect.end.x) < 0.05 or absf(point.y - rect.position.y) < 0.05 or absf(point.y - rect.end.y) < 0.05


func _file(id: int) -> void:
	var span := _spans[id]
	for chunk in WorldMap.chunks_in(WorldMap._bounds_of(span.points).grow(span.half + 8.0)):
		var here: PackedInt32Array = _by_chunk.get(chunk, PackedInt32Array())
		if not here.has(id):
			here.append(id)
			_by_chunk[chunk] = here


func _forget(id: int) -> void:
	_ends.erase(id)
	_stretches.erase(id)


## What was worked out before all the tiles around were read may have changed.
func forget_unsettled() -> void:
	_ends.clear()


## The span a number stands for now: halves that were joined share one.
func resolve(id: int) -> int:
	while id >= 0 and _spans[id].into >= 0:
		id = _spans[id].into
	return id


func span(id: int) -> Dictionary:
	return _spans[resolve(id)]


## The numbers of the bridges that reach into a chunk.
func in_chunk(chunk: Vector2i) -> PackedInt32Array:
	var here := PackedInt32Array()
	for id: int in _by_chunk.get(chunk, PackedInt32Array()):
		if _spans[id].into < 0:
			here.append(id)
	return here


func near(rect: Rect2) -> PackedInt32Array:
	var found := PackedInt32Array()
	for chunk in WorldMap.chunks_in(rect):
		for id in in_chunk(chunk):
			if not found.has(id):
				found.append(id)
	return found


## Places just past the ends of the bridges in a chunk that are still cut off by the
## edge of a map tile. The tile there has the rest of the bridge.
func loose_ends(chunk: Vector2i) -> PackedVector2Array:
	var places := PackedVector2Array()
	for id in in_chunk(chunk):
		var span := _spans[id]
		var points: PackedVector2Array = span.points
		if span.open[0]:
			places.append(points[0] + (points[0] - points[1]).normalized() * 1.0)
		if span.open[1]:
			places.append(points[-1] + (points[-1] - points[-2]).normalized() * 1.0)
	return places


func length(id: int) -> float:
	var all := stretches(id)
	return all[-1].to if not all.is_empty() else 0.0


## A bridge's straight stretches from its start to its end. Each is lengthened a little at
## a bend, so that together they cover the deck without a gap on the outside of it.
func stretches(id: int) -> Array:
	id = resolve(id)
	if _stretches.has(id):
		return _stretches[id]
	var span := _spans[id]
	var points: PackedVector2Array = span.points
	var all := []
	var along := 0.0
	for i in range(1, points.size()):
		var far := points[i - 1].distance_to(points[i])
		if far < 0.01:
			continue
		all.append({ "a": points[i - 1], "b": points[i], "from": along, "to": along + far, "way": (points[i] - points[i - 1]) / far, "before": 0.0, "after": 0.0 })
		along += far
	for i in range(1, all.size()):
		var bend := absf((all[i - 1].way as Vector2).angle_to(all[i].way))
		var more := minf(span.half * tan(minf(bend, 1.2) / 2.0), span.half)
		all[i - 1].after = more
		all[i].before = more
	_stretches[id] = all
	return all


## How high a bridge's deck is at its two ends: as high as the street that leads onto it.
## An end that a map tile cut off counts as level with the other.
func ends(id: int) -> Vector2:
	id = resolve(id)
	if _ends.has(id):
		return _ends[id]
	var world: WorldMap = _world.get_ref()
	var all := stretches(id)
	if all.is_empty() or world.ground.is_level():
		return Vector2.ZERO
	var span := _spans[id]
	var heights := Vector2(world.ground._street_height(all[0].a, all[0].way), world.ground._street_height(all[-1].b, all[-1].way))
	if span.open[0] and not span.open[1]:
		heights.x = heights.y
	elif span.open[1] and not span.open[0]:
		heights.y = heights.x
	_ends[id] = heights
	return heights


## How high a bridge's deck is this far along it.
func height(id: int, along: float) -> float:
	var heights := ends(id)
	var whole := length(id)
	return lerpf(heights.x, heights.y, clampf(along / whole, 0.0, 1.0)) if whole > 0.0 else heights.x


## The deck at a spot: Vector3(its height, the bridge's number, how far along the bridge),
## or Vector3.INF where there is none. `wider` adds to the deck's sides.
func find(spot: Vector2, wider := 0.0) -> Vector3:
	for id in in_chunk(WorldMap.chunk_of(spot)):
		var half: float = _spans[id].half + wider
		for stretch: Dictionary in stretches(id):
			var from: Vector2 = spot - stretch.a
			var along := from.dot(stretch.way)
			if along < -stretch.before or along > stretch.to - stretch.from + stretch.after or absf(from.dot((stretch.way as Vector2).orthogonal())) > half:
				continue
			var far: float = stretch.from + clampf(along, 0.0, stretch.to - stretch.from)
			return Vector3(height(id, far), id, far)
	return Vector3.INF


## How high the deck at a spot is, or NAN where there is none.
func deck_at(spot: Vector2) -> float:
	if _by_chunk.is_empty():
		return NAN
	var found := find(spot)
	return found.x if found != Vector3.INF else NAN


## How high someone at a point stands if a deck carries them, or NAN: where there is
## none, or it is far above them and they are under the bridge.
func carries(point: Vector3) -> float:
	var deck := deck_at(Vector2(point.x, point.z))
	return deck if not is_nan(deck) and point.y > deck - HEADROOM else NAN


## The four corners of each stretch of deck that reaches into a rectangle, with what
## Terrain.drape() needs to lay things on it: { "corners", "id", "a", "way", "from", "length" }.
func decks_in(rect: Rect2) -> Array:
	var found := []
	if _by_chunk.is_empty():
		return found
	for id in near(rect):
		var half: float = _spans[id].half
		for stretch: Dictionary in stretches(id):
			var way: Vector2 = stretch.way
			var side := way.orthogonal() * half
			var a: Vector2 = stretch.a - way * stretch.before
			var b: Vector2 = stretch.b + way * stretch.after
			var corners := PackedVector2Array([a - side, b - side, b + side, a + side])
			if WorldMap._bounds_of(corners).intersects(rect):
				found.append({ "corners": corners, "id": id, "a": stretch.a, "way": way, "from": stretch.from, "length": stretch.to - stretch.from })
	return found


## Cuts a line where it crosses water: [[points, true over water], ...] in order. The
## parts over water begin and end BANK before and after it. `waters` are outlines.
static func split_at_water(points: PackedVector2Array, waters: Array, boxes: Array) -> Array:
	var box := WorldMap._bounds_of(points)
	var wet: Array[Vector2] = [] # from and to, as lengths along the line
	var lengths := PackedFloat32Array([0.0])
	for i in range(1, points.size()):
		lengths.append(lengths[-1] + points[i - 1].distance_to(points[i]))
	for k in waters.size():
		if not (boxes[k] as Rect2).intersects(box):
			continue
		for piece in Geometry2D.intersect_polyline_with_polygon(points, waters[k]):
			if piece.size() >= 2:
				var from := _along(points, lengths, piece[0])
				var to := _along(points, lengths, piece[-1])
				wet.append(Vector2(minf(from, to) - BANK, maxf(from, to) + BANK))
	if wet.is_empty():
		return [[points, false]]
	wet.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
	var joined: Array[Vector2] = [wet[0]]
	for i in range(1, wet.size()):
		if wet[i].x <= joined[-1].y + BANK:
			joined[-1].y = maxf(joined[-1].y, wet[i].y)
		else:
			joined.append(wet[i])
	var parts := []
	var at := 0.0
	var whole := lengths[-1]
	for stretch in joined:
		var from := clampf(stretch.x, 0.0, whole)
		var to := clampf(stretch.y, 0.0, whole)
		if from - at > 0.05:
			parts.append([_between(points, lengths, at, from), false])
		if to - from > 0.05:
			parts.append([_between(points, lengths, from, to), true])
		at = to
	if whole - at > 0.05:
		parts.append([_between(points, lengths, at, whole), false])
	return parts


## How far along a line the place on it nearest to a spot is.
static func _along(points: PackedVector2Array, lengths: PackedFloat32Array, spot: Vector2) -> float:
	var best := 0.0
	var nearest := INF
	for i in range(1, points.size()):
		var on := Geometry2D.get_closest_point_to_segment(spot, points[i - 1], points[i])
		var away := on.distance_squared_to(spot)
		if away < nearest:
			nearest = away
			best = lengths[i - 1] + points[i - 1].distance_to(on)
	return best


## The part of a line between two lengths along it.
static func _between(points: PackedVector2Array, lengths: PackedFloat32Array, from: float, to: float) -> PackedVector2Array:
	var part := PackedVector2Array()
	for i in range(1, points.size()):
		if lengths[i] <= from or lengths[i - 1] >= to:
			continue
		var long := lengths[i] - lengths[i - 1]
		if part.is_empty():
			part.append(points[i - 1].lerp(points[i], clampf((from - lengths[i - 1]) / long, 0.0, 1.0)))
		part.append(points[i - 1].lerp(points[i], clampf((to - lengths[i - 1]) / long, 0.0, 1.0)))
	return part
