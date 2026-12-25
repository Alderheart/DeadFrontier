class_name BridgeMaker
extends RefCounted
## Builds the bridges of a chunk: what is drawn of them, and what is solid.
##
## A bridge is made in stations a few meters long, and each belongs to the chunk that
## its middle is in. Everything about a station is worked out from the bridge and the
## land right there, so a long bridge needs nothing from the chunks at its other end.
##
## There are four kinds (kind_of()):
##   plank:  a footbridge of wood, with a railing of posts and two rails.
##   slab:   a short road bridge, a concrete slab with a steel guardrail.
##   girder: a longer one, on concrete beams, with barriers and piers like walls.
##   truss:  girders of steel above the road on both sides, braced across the top.
##
## Where the land comes up to less than OPEN under the deck, the bridge stands on a
## block of concrete down to the ground: its abutment at either end, or all of a bridge
## over a creek. Further out it is open underneath.
##
## What vertices carry for bridge.gdshader: COLOR.rgb tints the picture, COLOR.a says
## what it is made of (MATERIALS), and UV is the place on a board in world units.

const STATION := 4.0
## Under this much room the bridge is closed down to the ground. World units.
const OPEN := 1.3
## People cannot walk under a deck with less room than this, and are kept out.
const WALK_UNDER := 2.4
## How far apart piers stand at most, by kind.
const BAYS := { "plank": 9.0, "slab": 14.0, "girder": 24.0, "truss": 44.0 }
## How thick the deck is, and how deep the beams under it go.
const DECK := { "plank": 0.12, "slab": 0.5, "girder": 0.3, "truss": 0.35 }
const BEAMS := { "plank": 0.32, "slab": 0.0, "girder": 1.1, "truss": 0.7 }
## What keeps people on a bridge is this much higher than anyone jumps.
const KEPT_IN := 2.8
const RAIL_HEIGHT := 1.1
const BARRIER_HEIGHT := 0.9
const TRUSS_HEIGHT := 6.0
const TRUSS_PANEL := 5.5

## COLOR.a for each material.
const CONCRETE := 0.0
const WOOD := 0.5
const STEEL := 1.0
const CONCRETE_TINT := Color(0.86, 0.84, 0.8)
const STAINED := Color(0.62, 0.6, 0.56)
const WOOD_TINT := Color(0.55, 0.42, 0.3)
const OLD_WOOD := Color(0.43, 0.35, 0.27)
const GALVANIZED := Color(0.7, 0.72, 0.74)
## The paints of trusses. One is picked for each bridge.
const PAINTS: Array[Color] = [Color(0.33, 0.45, 0.36), Color(0.46, 0.3, 0.24), Color(0.56, 0.58, 0.6), Color(0.3, 0.38, 0.46)]

var builder := MeshBuilder.new()
## Triangles that stop bullets and falling bodies, but not people: the decks.
var decks := PackedVector3Array()
## Triangles that stop people as well: piers and the concrete under a deck.
var walls := PackedVector3Array()
## What keeps people from stepping off a deck or under a low one, each
## [from, to, bottom, top], and whether it stands on the ground, in `grounded`.
var rails: Array = []
var grounded: Array[bool] = []

var _world: WorldMap
var _tint := Color.WHITE
var _material := CONCRETE


## Which of the four kinds a bridge is.
static func kind_of(world: WorldMap, id: int) -> String:
	return kind_of_span(world.bridges.span(id), world.bridges.length(id))


## The same for a span as Bridges holds it, and its length.
static func kind_of_span(span: Dictionary, length: float) -> String:
	if span.footpath:
		return "plank"
	if ["motorway", "trunk", "primary"].has(span.kind):
		return "girder"
	if length >= 26.0 and length <= 150.0 and PlaceSeed.rng(span.key, "bridge kind").randf() < 0.55:
		return "truss"
	return "slab" if length < 16.0 else "girder"


## A bridge cut into pieces no longer than STATION: each { "a", "b", "from", "to", "way" }.
static func stations_of(world: WorldMap, id: int) -> Array:
	var stations := []
	for stretch: Dictionary in world.bridges.stretches(id):
		var length: float = stretch.to - stretch.from
		var count := ceili(length / STATION)
		for i in count:
			var from := length * i / count
			var to := length * (i + 1) / count
			stations.append({ "a": stretch.a + stretch.way * from, "b": stretch.a + stretch.way * to, "from": stretch.from + from, "to": stretch.from + to, "way": stretch.way })
	return stations


## How much room there is under a bridge at a place on its middle line: down to the
## lowest land under the deck there.
static func room_under(world: WorldMap, id: int, spot: Vector2, way: Vector2, along: float) -> float:
	var side: Vector2 = way.orthogonal() * world.bridges.span(id).half
	var lowest := minf(world.ground.at(spot), minf(world.ground.at(spot + side), world.ground.at(spot - side)))
	return world.bridges.height(id, along) - lowest


## What keeps people on the decks near a rectangle and out from under low ones, for the
## paths of zombies: [from, to] of each piece that stands on the ground.
static func barriers_near(world: WorldMap, rect: Rect2) -> Array:
	var found := []
	for id in world.bridges.near(rect):
		var half: float = world.bridges.span(id).half
		for station: Dictionary in stations_of(world, id):
			var side: Vector2 = (station.way as Vector2).orthogonal() * half
			if not rect.intersects(Rect2(station.a, Vector2.ZERO).expand(station.b).grow(half)):
				continue
			var middle: Vector2 = (station.a + station.b) / 2.0
			if room_under(world, id, middle, station.way, (station.from + station.to) / 2.0) < WALK_UNDER:
				found.append([station.a + side, station.b + side])
				found.append([station.a - side, station.b - side])
	return found


## Builds the stations of every bridge whose middle is in a chunk.
func build(world: WorldMap, chunk: Vector2i) -> void:
	_world = world
	for id in world.bridges.in_chunk(chunk):
		var stations := stations_of(world, id)
		var kind := kind_of(world, id)
		for i in stations.size():
			if WorldMap.chunk_of((stations[i].a + stations[i].b) / 2.0) == chunk:
				_add_station(id, kind, stations, i)
		_add_piers(id, kind, chunk)
		if kind == "truss":
			_add_truss(id, chunk)


func _add_station(id: int, kind: String, stations: Array, index: int) -> void:
	var station: Dictionary = stations[index]
	var span := _world.bridges.span(id)
	var half: float = span.half
	var road_half: float = span.width / 2.0
	var way: Vector2 = station.way
	var side := way.orthogonal()
	var a: Vector2 = station.a
	var b: Vector2 = station.b
	var top_a := _world.bridges.height(id, station.from)
	var top_b := _world.bridges.height(id, station.to)
	var thick: float = DECK[kind]
	var at := func(spot: Vector2, height: float) -> Vector3: return Vector3(spot.x, height, spot.y)
	var left_a: Vector3 = at.call(a - side * half, top_a)
	var left_b: Vector3 = at.call(b - side * half, top_b)
	var right_a: Vector3 = at.call(a + side * half, top_a)
	var right_b: Vector3 = at.call(b + side * half, top_b)
	var down := Vector3.DOWN * thick
	# The top. A road covers its own width with asphalt, so only the edges are seen.
	if kind == "plank":
		_paint(WOOD_TINT, WOOD)
		var up := Vector3.UP * 0.03
		_face([left_a + up, left_b + up, right_b + up, right_a + up], Vector3.UP, Vector2(station.from, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 0.0))
	else:
		_paint(CONCRETE_TINT, CONCRETE)
		var inner := side * (road_half - 0.1)
		var up := Vector3.UP * 0.004
		_face([left_a + up, left_b + up, at.call(b - inner, top_b) + up, at.call(a - inner, top_a) + up], Vector3.UP)
		_face([at.call(a + inner, top_a) + up, at.call(b + inner, top_b) + up, right_b + up, right_a + up], Vector3.UP)
	decks.append_array([left_a, left_b, right_b, left_a, right_b, right_a])
	# How much room is under each end says whether the bridge is open there.
	var room_a := room_under(_world, id, a, way, station.from)
	var room_b := room_under(_world, id, b, way, station.to)
	var open := (room_a + room_b) / 2.0 >= OPEN
	_paint(OLD_WOOD if kind == "plank" else STAINED, WOOD if kind == "plank" else CONCRETE)
	var out := Vector3(side.x, 0.0, side.y)
	if open:
		# Its underside and edges, and the beams it lies on.
		_face([left_a + down, right_a + down, right_b + down, left_b + down], Vector3.DOWN)
		decks.append_array([left_a + down, right_a + down, right_b + down, left_a + down, right_b + down, left_b + down])
		_face([left_a, left_a + down, left_b + down, left_b], -out, Vector2(station.from, 0.0))
		_face([right_a, right_b, right_b + down, right_a + down], out, Vector2(station.from, 0.0))
		var deep: float = BEAMS[kind]
		if deep > 0.0:
			var places := PackedFloat32Array([-0.82, 0.82] if kind != "girder" else [-0.86, -0.3, 0.3, 0.86])
			for place in places:
				var middle_a: Vector3 = at.call(a + side * half * place, top_a - thick)
				var middle_b: Vector3 = at.call(b + side * half * place, top_b - thick)
				_beam(middle_a + Vector3.DOWN * deep / 2.0, middle_b + Vector3.DOWN * deep / 2.0, 0.34 if kind != "plank" else 0.16, deep)
	else:
		# Concrete down to the ground on both sides, so that the fill under the road is hidden.
		_paint(STAINED, CONCRETE)
		for hand: float in [-1.0, 1.0]:
			var edge_a := a + side * half * hand
			var edge_b := b + side * half * hand
			var foot_a: Vector3 = at.call(edge_a, minf(_world.ground.at(edge_a), top_a) - 0.4)
			var foot_b: Vector3 = at.call(edge_b, minf(_world.ground.at(edge_b), top_b) - 0.4)
			var corners := [at.call(edge_a, top_a), at.call(edge_b, top_b), foot_b, foot_a]
			_face(corners, out * hand)
			walls.append_array([corners[0], corners[1], corners[2], corners[0], corners[2], corners[3]])
	# Where the closed part ends, a wall across under the deck: the abutment's face.
	for end in 2:
		var other := index + (1 if end == 1 else -1)
		if other < 0 or other >= stations.size():
			continue
		var next: Dictionary = stations[other]
		var next_open := (room_under(_world, id, next.a, next.way, next.from) + room_under(_world, id, next.b, next.way, next.to)) / 2.0 >= OPEN
		if open or not next_open:
			continue
		var spot := b if end == 1 else a
		var top := top_b if end == 1 else top_a
		var foot := minf(_world.ground.at(spot - side * half), _world.ground.at(spot + side * half)) - 1.5
		var corners := [at.call(spot - side * half, top), at.call(spot + side * half, top), at.call(spot + side * half, foot), at.call(spot - side * half, foot)]
		_paint(STAINED, CONCRETE)
		_face(corners, Vector3(way.x, 0.0, way.y) * (1.0 if end == 1 else -1.0))
		walls.append_array([corners[0], corners[1], corners[2], corners[0], corners[2], corners[3]])
	_add_sides(id, kind, station, at)
	# Nobody steps off the side, and nobody walks in under a deck that is too low.
	var low := minf(room_a, room_b) < WALK_UNDER
	for hand: float in [-1.0, 1.0]:
		var bottom := minf(top_a, top_b) - thick
		if low:
			bottom = minf(bottom, minf(_world.ground.at(a + side * half * hand), _world.ground.at(b + side * half * hand)) - 1.0)
		rails.append([a + side * (half - 0.1) * hand, b + side * (half - 0.1) * hand, bottom, maxf(top_a, top_b) + KEPT_IN])
		grounded.append(low)


## What runs along both edges of a station: a railing, a guardrail or a barrier.
func _add_sides(id: int, kind: String, station: Dictionary, at: Callable) -> void:
	var span := _world.bridges.span(id)
	var half: float = span.half
	var way: Vector2 = station.way
	var side := way.orthogonal()
	var top_a := _world.bridges.height(id, station.from)
	var top_b := _world.bridges.height(id, station.to)
	for hand: float in [-1.0, 1.0]:
		var edge := side * (half - 0.22) * hand
		var a: Vector3 = at.call(station.a + edge, top_a)
		var b: Vector3 = at.call(station.b + edge, top_b)
		match kind:
			"plank":
				_paint(OLD_WOOD, WOOD)
				_beam(a, a + Vector3.UP * RAIL_HEIGHT, 0.13, 0.13, true)
				_paint(WOOD_TINT, WOOD)
				_beam(a + Vector3.UP * RAIL_HEIGHT, b + Vector3.UP * RAIL_HEIGHT, 0.16, 0.08)
				_beam(a + Vector3.UP * RAIL_HEIGHT * 0.5, b + Vector3.UP * RAIL_HEIGHT * 0.5, 0.05, 0.14)
			"slab", "truss":
				# Steel posts with a rail of folded sheet between them, as beside a highway.
				_paint(GALVANIZED, STEEL)
				_beam(a, a + Vector3.UP * 0.8, 0.12, 0.16, true)
				_beam(a.lerp(b, 0.5), a.lerp(b, 0.5) + Vector3.UP * 0.8, 0.12, 0.16, true)
				var inward := Vector3(side.x, 0.0, side.y) * -hand * 0.1
				_beam(a + Vector3.UP * 0.62 + inward, b + Vector3.UP * 0.62 + inward, 0.07, 0.3)
			_:
				# A concrete barrier: wide at the foot and narrow at the top.
				_paint(CONCRETE_TINT, CONCRETE)
				var out := Vector3(side.x, 0.0, side.y) * hand
				var up := Vector3.UP * BARRIER_HEIGHT
				var knee := Vector3.UP * 0.3
				var shape := [[a - out * 0.26, b - out * 0.26], [a - out * 0.14 + knee, b - out * 0.14 + knee], [a - out * 0.1 + up, b - out * 0.1 + up],
						[a + out * 0.1 + up, b + out * 0.1 + up], [a + out * 0.2, b + out * 0.2]]
				for i in shape.size() - 1:
					var p: Array = shape[i]
					var q: Array = shape[i + 1]
					_face([p[0], q[0], q[1], p[1]], (q[0] - p[0] as Vector3).cross(p[1] - p[0]).normalized() * hand)


## Piers stand under an open bridge every BAYS at most, counted from its middle so that
## every chunk agrees on where. Each belongs to the chunk it stands in.
func _add_piers(id: int, kind: String, chunk: Vector2i) -> void:
	var span := _world.bridges.span(id)
	var length := _world.bridges.length(id)
	var bays := maxi(1, ceili(length / BAYS[kind]))
	for i in range(1, bays):
		var along := length * i / bays
		var place := _place_along(id, along)
		var spot: Vector2 = place[0]
		var way: Vector2 = place[1]
		if WorldMap.chunk_of(spot) != chunk or room_under(_world, id, spot, way, along) < OPEN + 0.6:
			continue
		var side := way.orthogonal()
		var top: float = _world.bridges.height(id, along) - DECK[kind] - BEAMS[kind]
		var half: float = span.half
		var reach := half * 0.9
		# Deep enough to stand in the bed of a river whose water was cut out of the land.
		var foot := minf(_world.ground.at(spot), minf(_world.ground.at(spot + side * reach), _world.ground.at(spot - side * reach))) - 2.5
		if kind == "plank":
			# Two posts with a beam across.
			_paint(OLD_WOOD, WOOD)
			for hand: float in [-1.0, 1.0]:
				var post := spot + side * half * 0.82 * hand
				_beam(Vector3(post.x, foot, post.y), Vector3(post.x, top, post.y), 0.2, 0.2, true)
				_block(post, way, side, 0.1, 0.1, foot, top)
			continue
		_paint(STAINED, CONCRETE)
		var thick := 0.9 if kind == "girder" else 0.7
		var cap := 0.5
		var corners := PackedVector2Array([spot - way * thick / 2.0 - side * reach * 0.8, spot + way * thick / 2.0 - side * reach * 0.8, spot + way * thick / 2.0 + side * reach * 0.8, spot - way * thick / 2.0 + side * reach * 0.8])
		_box(corners, foot, top - cap, true)
		# The cap it carries the beams on, a little wider than the pier.
		var wide := PackedVector2Array([spot - way * (thick / 2.0 + 0.2) - side * reach, spot + way * (thick / 2.0 + 0.2) - side * reach, spot + way * (thick / 2.0 + 0.2) + side * reach, spot - way * (thick / 2.0 + 0.2) + side * reach])
		_box(wide, top - cap, top, true)


## The steel of a truss bridge: on each side a top and a bottom chord with posts and
## diagonals between them, leaning in at the ends, and struts across the top.
func _add_truss(id: int, chunk: Vector2i) -> void:
	var span := _world.bridges.span(id)
	var length := _world.bridges.length(id)
	var bays := maxi(1, ceili(length / BAYS.truss))
	_paint(PAINTS[PlaceSeed.rng(span.key, "truss paint").randi() % PAINTS.size()], STEEL)
	var reach: float = span.half - 0.05
	for bay in bays:
		var from := length * bay / bays
		var to := length * (bay + 1) / bays
		var panels := maxi(2, roundi((to - from) / TRUSS_PANEL))
		# Each joint of the bay: where it is, the height of the deck there, and the way across.
		var joints := []
		for i in panels + 1:
			var along := lerpf(from, to, float(i) / panels)
			var place := _place_along(id, along)
			joints.append([place[0], _world.bridges.height(id, along), (place[1] as Vector2).orthogonal()])
		for i in panels:
			var middle: Vector2 = ((joints[i][0] as Vector2) + joints[i + 1][0]) / 2.0
			if WorldMap.chunk_of(middle) != chunk:
				continue
			var first := i == 0
			var last := i == panels - 1
			for hand: float in [-1.0, 1.0]:
				var low_a := _joint(joints[i], reach * hand, 0.15)
				var low_b := _joint(joints[i + 1], reach * hand, 0.15)
				var high_a := _joint(joints[i], reach * hand, TRUSS_HEIGHT)
				var high_b := _joint(joints[i + 1], reach * hand, TRUSS_HEIGHT)
				_beam(low_a, low_b, 0.3, 0.36)
				if first:
					# The end post leans in to the top chord.
					_beam(low_a, high_b, 0.34, 0.34)
				elif last:
					_beam(high_a, low_b, 0.34, 0.34)
					_beam(low_a, high_a, 0.24, 0.24, true)
				else:
					_beam(high_a, high_b, 0.34, 0.34)
					_beam(low_a, high_a, 0.24, 0.24, true)
					# Diagonals lean toward the middle of the bay.
					if i < panels / 2:
						_beam(high_a, low_b, 0.2, 0.2)
					else:
						_beam(low_a, high_b, 0.2, 0.2)
			# Struts across the top, and a cross of thinner ones between them.
			if not first:
				var left := _joint(joints[i], -reach, TRUSS_HEIGHT)
				var right := _joint(joints[i], reach, TRUSS_HEIGHT)
				_beam(left, right, 0.22, 0.26)
				if not last:
					_beam(left, _joint(joints[i + 1], reach, TRUSS_HEIGHT), 0.12, 0.12)
					_beam(right, _joint(joints[i + 1], -reach, TRUSS_HEIGHT), 0.12, 0.12)
			# The steel stops people and bullets where it comes down to the deck.
			for hand: float in [-1.0, 1.0]:
				var low := _joint(joints[i], reach * hand, 0.0)
				var corners := [low, _joint(joints[i + 1], reach * hand, 0.0), _joint(joints[i + 1], reach * hand, 0.5), low + Vector3.UP * 0.5]
				walls.append_array([corners[0], corners[1], corners[2], corners[0], corners[2], corners[3]])


static func _joint(joint: Array, across: float, up: float) -> Vector3:
	var spot: Vector2 = joint[0] + (joint[2] as Vector2) * across
	return Vector3(spot.x, joint[1] + up, spot.y)


## The place this far along a bridge, and which way it runs there.
func _place_along(id: int, along: float) -> Array:
	var stretches := _world.bridges.stretches(id)
	for stretch: Dictionary in stretches:
		if along <= stretch.to:
			return [stretch.a + stretch.way * (along - stretch.from), stretch.way]
	return [stretches[-1].b, stretches[-1].way]


func _paint(tint: Color, material: float) -> void:
	_tint = tint
	_material = material
	builder.color = Color(tint, material)


## A flat face with four corners. `uv` is the place of its first corner on a board, and
## the board runs along `long`, for wood.
func _face(corners: Array, normal: Vector3, uv := Vector2.ZERO, across := Vector2(1.0, 0.0), long := Vector2(0.0, 1.0)) -> void:
	var a: Vector3 = corners[0]
	var b: Vector3 = corners[1]
	var c: Vector3 = corners[2]
	var d: Vector3 = corners[3]
	var first := a.distance_to(b)
	var second := b.distance_to(c)
	var uvs := [uv, uv + across * first, uv + across * first + long * second, uv + long * second]
	for index: int in [0, 1, 2, 0, 2, 3]:
		builder.vertices.append(corners[index])
		builder.normals.append(normal)
		builder.colors.append(builder.color)
		builder.uvs.append(uvs[index])
		builder.uv2s.append(Vector2.ZERO)


## A straight bar from one point to another, `wide` across and `deep` the other way. An
## upright one stops people and bullets.
func _beam(from: Vector3, to: Vector3, wide: float, deep: float, solid := false) -> void:
	var way := (to - from).normalized()
	# Across is level, and for an upright bar it is whatever is left.
	var across := way.cross(Vector3.UP)
	across = Vector3.RIGHT if across.length() < 0.01 else across.normalized()
	var other := across.cross(way).normalized()
	var w := across * wide / 2.0
	var d := other * deep / 2.0
	var sides := [[-w - d, w - d, -other], [w - d, w + d, across], [w + d, -w + d, other], [-w + d, -w - d, -across]]
	for face: Array in sides:
		_face([from + face[0], to + face[0], to + face[1], from + face[1]], face[2], Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0))
	_face([from - w - d, from + w - d, from + w + d, from - w + d], -way)
	_face([to - w - d, to - w + d, to + w + d, to + w - d], way)
	if solid:
		var low := from if from.y < to.y else to
		_block(Vector2(low.x, low.z), Vector2(1, 0), Vector2(0, 1), wide / 2.0, deep / 2.0, minf(from.y, to.y), maxf(from.y, to.y))


## A box of four corners on the ground, from one height to another, drawn and solid.
func _box(corners: PackedVector2Array, bottom: float, top: float, solid: bool) -> void:
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for corner in corners:
		low.append(Vector3(corner.x, bottom, corner.y))
		high.append(Vector3(corner.x, top, corner.y))
	for i in 4:
		var j := (i + 1) % 4
		var normal := (high[i] - low[i]).cross(low[j] - low[i]).normalized()
		var middle := (corners[0] + corners[1] + corners[2] + corners[3]) / 4.0
		if normal.dot(Vector3(corners[i].x - middle.x, 0.0, corners[i].y - middle.y)) < 0.0:
			normal = -normal
		_face([low[i], low[j], high[j], high[i]], normal)
		if solid:
			walls.append_array([low[i], low[j], high[j], low[i], high[j], high[i]])
	_face([high[0], high[1], high[2], high[3]], Vector3.UP)
	_face([low[3], low[2], low[1], low[0]], Vector3.DOWN)


## Makes a small upright box solid without drawing it.
func _block(middle: Vector2, way: Vector2, side: Vector2, half_way: float, half_side: float, bottom: float, top: float) -> void:
	var corners := [middle - way * half_way - side * half_side, middle + way * half_way - side * half_side, middle + way * half_way + side * half_side, middle - way * half_way + side * half_side]
	for i in 4:
		var p: Vector2 = corners[i]
		var q: Vector2 = corners[(i + 1) % 4]
		walls.append_array([Vector3(p.x, bottom, p.y), Vector3(q.x, bottom, q.y), Vector3(q.x, top, q.y), Vector3(p.x, bottom, p.y), Vector3(q.x, top, q.y), Vector3(p.x, top, p.y)])
