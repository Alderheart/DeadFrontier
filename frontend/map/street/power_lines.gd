class_name PowerLines
extends RefCounted
## Wooden power poles along streets and the cables between them, a tile at a time. The
## map has neither, so they are made up, except where BuildingDetails has the real ones
## of a place. The rules:
##
## 1. Poles stand along one side of every ordinary street: the side farther north, or
##    east where that is no help. So a street that the map has in pieces keeps to one side.
## 2. They are about SPAN apart, with one near each junction and each sharp bend.
## 3. They stand in the strip between the kerb and the sidewalk, or where that would be,
##    and move along the street to keep clear of roads, paths, driveways, walls, fences
##    and other objects. Where there is no room, the cables go on to the next one.
## 4. Streets that meet share a pole at the corner, or else the last pole of one is
##    joined to the nearest of the other.
## 5. Where someone put the real poles, the street has those, and made-up ones only
##    farther along.
## 6. No cable goes through a building, or is longer than LONGEST.
## 7. Some poles carry transformers. Those that cables leave to the side have a second
##    crossarm for them.
##
## A street that goes on in the next tile has an open end here. Once both tiles are read,
## WorldMap.cables_in() ties the two ends together.

const STREETS := ["minor", "tertiary", "secondary", "primary"]
## World units, all of these. Real poles in a town are 30 to 45 m apart.
const SPAN := 30.0 * WorldMap.SCALE
const LONGEST := 75.0
const KERB_GAP := 1.0
const REACH := 0.35
## From the edge of a tile to the nearest pole on each side of it.
const EDGE := SPAN / 2.0
const END := 4.0
## Where a street wants a pole, it takes one that stands this close already.
const SHARE := 11.0
const SHARE_AT_CORNER := 19.0
## A street belongs to a pole put by hand this close to its kerb.
const BY_HAND := 6.0
## How far a pole may move along its street to find room.
const NUDGES: Array[float] = [0.0, 2.5, -2.5, 5.0, -5.0, 7.5, -7.5, 10.0, -10.0, 13.0, -13.0]
const NORTH := Vector2(0.35, -1.0)
## A bend with a pole of its own, as the cosine of the angle.
const SHARP := 0.9
const TRANSFORMER_CHANCE := 0.3
## Two ends at the edge of a tile this close are of the same street.
const SAME_EDGE := 4.0

## Where cables hang on a pole, as [across it, height, half as thick as the cable, how far
## it sags for each unit of length]. The model in make_street_objects.gd matches this.
const HOOKS: Array[Array] = [
	[-1.12, 11.62, 0.02, 0.022], [0.0, 12.38, 0.02, 0.022], [1.12, 11.62, 0.02, 0.022],
	[0.2, 9.5, 0.025, 0.024], [0.2, 8.3, 0.055, 0.027], [0.2, 7.8, 0.03, 0.031],
]
## The first three hang this much lower on the second crossarm.
const SIDE_ARM := 1.1
## A pole from afar, when it is a few thick lines (see sticks_of()): how high it is and
## half as thick, then half the length, the height and half the thickness of its crossarm,
## and for a transformer's cans how far from the pole they are, their bottom, their top
## and half their thickness. All as the model has them.
const POLE := [12.06, 0.17]
const ARM := [1.28, 11.35, 0.07]
const CANS := [0.56, 9.85, 10.78, 0.29]
## What a line of a pole is made of.
enum Stick { CABLE, TIMBER, POST, CAN }
## Straight pieces that a cable is drawn in.
const PIECES := 8

## Results. Poles are as StreetObjects.object_at() makes them. `cables` holds
## { "a", "b" }, the two poles of each stretch, and `open_ends` { "at", "pole" }, where a
## street leaves the tile and the last pole before that.
var poles: Array[Dictionary] = []
var cables: Array[Dictionary] = []
var open_ends: Array[Dictionary] = []

var _roads: StreetObjects
var _lots: DrivewayMaker
var _fences: Array[PackedVector2Array] = []
var _ways: Array[Array] = []
var _way_grid := {}
var _fence_grid := {}
var _given: Array[Dictionary] = []
## The numbers of two poles, the lower first -> true, once there is a cable.
var _joined := {}


## `roads` knows the tile's roads and what stands beside them, and `lots` its buildings.
## `ways` are paths and driveways, as StreetFurniture.places() takes them. `given` are
## poles put by hand: { "at", "transformer" }.
func make(streets: Array[Dictionary], roads: StreetObjects, lots: DrivewayMaker, ways: Array[Array], fences: Array[PackedVector2Array],
		given: Array[Dictionary], tile_rect: Rect2, budget: FrameBudget = null) -> void:
	_roads = roads
	_lots = lots
	_ways = ways
	_fences = fences
	_given = given
	for i in ways.size():
		SidewalkMaker._file(_way_grid, i, ways[i][2].position, ways[i][2].end)
		if budget:
			await budget.check()
	for i in fences.size():
		var box := WorldMap._bounds_of(fences[i]).grow(1.0)
		SidewalkMaker._file(_fence_grid, i, box.position, box.end)
	if budget:
		await budget.check()
	var tile_polygon := WorldMap._rect_polygon(tile_rect)
	var loose: Array[Dictionary] = [] # ends of streets within the tile
	for street in streets:
		if budget:
			await budget.check()
		if not STREETS.has(street.kind) or not street.level.is_empty() or street.points.size() < 2:
			continue
		for line in Geometry2D.intersect_polyline_with_polygon(street.points, tile_polygon):
			var length := LaneLines._length(line)
			if length < END * 2.0:
				continue
			var row := _row_along(street, line, length, tile_rect)
			for i in range(1, row.size()):
				_join(row[i - 1], row[i])
			if row.is_empty():
				continue
			for end: Array in [[line[0], row[0]], [line[-1], row[-1]]]:
				if _at_edge(end[0], tile_rect):
					open_ends.append({ "at": end[0], "pole": end[1] })
				else:
					loose.append({ "pole": end[1], "row": row })
			if budget:
				await budget.check()
	for end in loose:
		_join_nearest(end)
		if budget:
			await budget.check()
	for pole in poles:
		if pole.has("side"):
			pole.kind = "PowerPoleCorner"
		elif pole.transformer:
			pole.kind = "PowerPoleTransformer"


static func _at_edge(spot: Vector2, rect: Rect2) -> bool:
	return not rect.grow(-0.1).has_point(spot)


## The poles along one street, in order.
func _row_along(street: Dictionary, line: PackedVector2Array, length: float, tile_rect: Rect2) -> Array[Dictionary]:
	var side := signf((line[-1] - line[0]).orthogonal().dot(NORTH))
	if side == 0.0:
		side = 1.0
	var row: Array[Dictionary] = []
	for place in _places_along(street, line, length, tile_rect):
		var pole: Dictionary = _put_given(street, line, place.given) if place.has("given") else _put(street, line, place, side, length)
		if not pole.is_empty() and (row.is_empty() or not is_same(row[-1], pole)):
			row.append(pole)
	return row


## Where along a street poles are wanted: { "along", "corner": at a junction, "given" }.
func _places_along(street: Dictionary, line: PackedVector2Array, length: float, tile_rect: Rect2) -> Array[Dictionary]:
	var fixed: Array[Dictionary] = []
	for given in _given:
		var on := LaneLines._along(line, given.at)
		if on.y < street.half + BY_HAND:
			fixed.append({ "along": on.x, "given": given })
	var by_hand := fixed.duplicate()
	var add := func(along: float, corner: bool, gap: float) -> void:
		var crowded := by_hand.any(func(other: Dictionary) -> bool: return absf(other.along - along) < SPAN * 0.6) \
				or fixed.any(func(other: Dictionary) -> bool: return absf(other.along - along) < gap)
		if not crowded and along >= 0.0 and along <= length:
			fixed.append({ "along": along, "corner": corner })
	# The ends first, as the next tile counts on the one at its edge.
	for end: Array in [[line[0], 0.0, 1.0], [line[-1], length, -1.0]]:
		var edge := _at_edge(end[0], tile_rect)
		add.call(end[1] + end[2] * minf(EDGE if edge else END, length / 2.0), not edge, SHARE)
	var bounds := WorldMap._bounds_of(line).grow(LaneLines.ON_STREET)
	var corners: Array[float] = []
	for cell in StreetObjects._cells(bounds):
		for junction: Dictionary in _roads._junctions.get(cell, []):
			if junction.streets >= 3 and bounds.has_point(junction.at):
				var on := LaneLines._along(line, junction.at)
				if on.y < LaneLines.ON_STREET:
					corners.append(on.x)
	corners.sort()
	for along in corners:
		add.call(along, true, SPAN * 0.6)
	var gone := 0.0
	for i in range(1, line.size() - 1):
		gone += line[i - 1].distance_to(line[i])
		if (line[i] - line[i - 1]).normalized().dot((line[i + 1] - line[i]).normalized()) < SHARP:
			add.call(gone, false, SPAN * 0.6)
	fixed.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return one.along < other.along)
	var places: Array[Dictionary] = []
	for i in fixed.size():
		if i > 0:
			var from: float = fixed[i - 1].along
			var gap: float = fixed[i].along - from
			var count := maxi(1, roundi(gap / SPAN))
			for n in range(1, count):
				places.append({ "along": from + gap * n / count, "corner": false })
		places.append(fixed[i])
	return places


## Puts up a pole, or finds one that will do. Empty if there is no room for any.
func _put(street: Dictionary, line: PackedVector2Array, place: Dictionary, side: float, length: float) -> Dictionary:
	var share := SHARE_AT_CORNER if place.corner else SHARE
	var wanted := _beside(line, place.along, side * (street.half + KERB_GAP))
	var near := _nearest(wanted[0], share)
	if not near.is_empty():
		return near
	for nudge in NUDGES:
		var along: float = place.along + nudge
		if along < 0.0 or along > length:
			continue
		var spot := _beside(line, along, side * (street.half + KERB_GAP))
		if _has_room(spot[0]):
			return _add(spot[0], spot[1], PlaceSeed.rng([street.key, roundi(along / SPAN)], "transformer").randf() < TRANSFORMER_CHANCE)
	return {}


## One that was put by hand, moved to the kerb if the street is drawn over it.
func _put_given(street: Dictionary, line: PackedVector2Array, given: Dictionary) -> Dictionary:
	if given.has("pole"):
		return given.pole
	var on := LaneLines._along(line, given.at)
	var middle := _beside(line, on.x, 0.0)
	var side := signf((given.at - middle[0]).dot(_beside(line, on.x, 1.0)[0] - middle[0]))
	for nudge in NUDGES:
		var spot := _beside(line, on.x + nudge, side * maxf(on.y, street.half + KERB_GAP))
		if _has_room(spot[0]):
			given.pole = _add(spot[0], spot[1], given.transformer)
			return given.pole
	return {}


func _add(at: Vector2, along: Vector2, transformer: bool) -> Dictionary:
	var pole := StreetObjects.object_at("PowerPole", at, along)
	pole.merge({ "along": along, "transformer": transformer, "heading": Vector2.ZERO, "made": true, "number": poles.size() })
	poles.append(pole)
	# So that benches and trash cans make room for it.
	_roads._placed.get_or_add(StreetObjects._cell(at), []).append(pole)
	return pole


## [a place beside a line, the way the line runs there].
static func _beside(line: PackedVector2Array, along: float, out: float) -> Array[Vector2]:
	var before := 0.0
	for i in range(1, line.size()):
		var length := line[i - 1].distance_to(line[i])
		if length > 0.0 and (along <= before + length or i == line.size() - 1):
			var way := (line[i] - line[i - 1]) / length
			return [line[i - 1] + way * clampf(along - before, 0.0, length) + way.orthogonal() * out, way]
		before += length
	return [line[0], Vector2.RIGHT]


func _nearest(spot: Vector2, reach: float, but_not: Array[Dictionary] = []) -> Dictionary:
	var best := reach
	var found := {}
	for object: Dictionary in _roads._placed_near(spot, reach):
		if object.has("made") and object.at.distance_to(spot) < best and not but_not.any(func(other: Dictionary) -> bool: return is_same(other, object)):
			best = object.at.distance_to(spot)
			found = object
	return found


## Only by what the tile itself has, so that it does not matter which tiles were read before.
func _has_room(at: Vector2) -> bool:
	if not _roads.is_off_roads(at, KERB_GAP - 0.1) or not _roads.is_apart(at, REACH + 0.4):
		return false
	for n in SidewalkMaker._near(_way_grid, Rect2(at, Vector2.ZERO)):
		if _ways[n][2].has_point(at) and WorldMap._distance_to_line(at, _ways[n][0]) < _ways[n][1] + REACH:
			return false
	var box := Rect2(at, Vector2.ZERO).grow(1.0)
	for n in SidewalkMaker._near(_lots._outline_grid, box):
		if _lots._boxes[n].intersects(box) and (Geometry2D.is_point_in_polygon(at, _lots._outlines[n]) or WorldMap._distance_to_outline(at, _lots._outlines[n]) < 0.6):
			return false
	return not Array(SidewalkMaker._near(_fence_grid, box)).any(func(n: int) -> bool: return WorldMap._distance_to_line(at, _fences[n]) < REACH + 0.2)


func _join_nearest(end: Dictionary) -> void:
	# At a corner that two streets share, nothing is missing.
	if end.pole.get("rows", 0) > 2:
		return
	var other := _nearest(end.pole.at, LONGEST, end.row)
	if not other.is_empty():
		_join(end.pole, other)


func _join(a: Dictionary, b: Dictionary) -> void:
	var length: float = a.at.distance_to(b.at)
	var pair := Vector2i(mini(a.number, b.number), maxi(a.number, b.number))
	if length < 0.5 or length > LONGEST or _joined.has(pair):
		return
	var line := PackedVector2Array([a.at, b.at])
	var box := WorldMap._bounds_of(line)
	for n in SidewalkMaker._near(_lots._outline_grid, box):
		if _lots._boxes[n].intersects(box) and not Geometry2D.intersect_polyline_with_polygon(line, _lots._outlines[n]).is_empty():
			return
	_joined[pair] = true
	cables.append({ "a": a, "b": b })
	for pole: Dictionary in [a, b]:
		pole.rows = pole.get("rows", 0) + 1
		if _leaves_sideways(pole, a.at - b.at):
			pole.side = true


static func _leaves_sideways(pole: Dictionary, way: Vector2) -> bool:
	return absf(pole.along.dot(way.normalized())) < 0.7


## Where the cables of a stretch hang on one of its poles, from left to right for someone
## who looks along `way`.
static func hooks_on(pole: Dictionary, way: Vector2) -> PackedVector3Array:
	var sideways := _leaves_sideways(pole, way)
	var arm: Vector2 = pole.along if sideways else pole.along.orthogonal()
	if arm.dot(way.orthogonal()) < 0.0:
		arm = -arm
	var hooks := PackedVector3Array()
	for i in HOOKS.size():
		var at: Vector2 = pole.at + arm * HOOKS[i][0]
		hooks.append(Vector3(at.x, HOOKS[i][1] - (SIDE_ARM if sideways and i < 3 else 0.0), at.y))
	return hooks


## A pole as a few thick lines, for where it is too far off to draw its model:
## [from, to, half as thick, which Stick]. It stands at height 0.
static func sticks_of(pole: Dictionary) -> Array[Array]:
	var foot := Vector3(pole.at.x, 0.0, pole.at.y)
	var along := Vector3(pole.along.x, 0.0, pole.along.y)
	var across := along.cross(Vector3.UP)
	var sticks: Array[Array] = [[foot, foot + Vector3.UP * POLE[0], POLE[1], Stick.POST]]
	var arms: Array[Vector3] = [across * ARM[0] + Vector3.UP * ARM[1]]
	if pole.kind == "PowerPoleCorner":
		arms.append(along * ARM[0] + Vector3.UP * (ARM[1] - SIDE_ARM))
	for arm in arms:
		sticks.append([foot + arm * Vector3(-1.0, 1.0, -1.0), foot + arm, ARM[2], Stick.TIMBER])
	if pole.kind == "PowerPoleTransformer":
		for side: float in [-1.0, 1.0]:
			var can := foot + across * CANS[0] * side
			sticks.append([can + Vector3.UP * CANS[1], can + Vector3.UP * CANS[2], CANS[3], Stick.CAN])
	return sticks


## The line each cable between two poles hangs along, in order of HOOKS, as that many
## straight pieces. `rise` is how high the ground is at the foot of each pole.
static func hang(a: Dictionary, b: Dictionary, rise: Vector2, pieces := PIECES) -> Array[PackedVector3Array]:
	var way: Vector2 = (b.at - a.at).normalized()
	var from := hooks_on(a, way)
	var to := hooks_on(b, way)
	var lines: Array[PackedVector3Array] = []
	for i in HOOKS.size():
		from[i].y += rise.x
		to[i].y += rise.y
		var sag: float = HOOKS[i][3] * from[i].distance_to(to[i])
		var points := PackedVector3Array()
		for n in pieces + 1:
			var t := float(n) / pieces
			points.append(from[i].lerp(to[i], t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
		lines.append(points)
	return lines


## Adds the cables between two poles for cables.gdshader, which makes each as wide as it
## must be: the normal is the way it runs, UV.x which side of it a corner is on, and
## UV.y half its thickness.
static func draw(builder: MeshBuilder, a: Dictionary, b: Dictionary, ground: Terrain = null) -> void:
	# Each pole stands on the ground at its foot.
	var lines := hang(a, b, Vector2(ground.at(a.at), ground.at(b.at)) if ground else Vector2.ZERO)
	for i in HOOKS.size():
		var points := lines[i]
		for n in PIECES:
			# The same at a point for the pieces on both sides of it, so that they meet.
			var ways: Array[Vector3] = []
			for k: int in [n, n + 1]:
				ways.append((points[mini(k + 1, PIECES)] - points[maxi(k - 1, 0)]).normalized())
			for corner: Array in [[0, -1.0], [1, -1.0], [1, 1.0], [0, -1.0], [1, 1.0], [0, 1.0]]:
				builder.vertices.append(points[n + corner[0]])
				builder.normals.append(ways[corner[0]])
				builder.colors.append(Color.WHITE)
				builder.uvs.append(Vector2(corner[1], HOOKS[i][2]))
				builder.uv2s.append(Vector2.ZERO)
