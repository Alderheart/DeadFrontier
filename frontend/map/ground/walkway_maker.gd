class_name WalkwayMaker
extends RefCounted
## Lays the walkways that BuildingDetails has for single buildings: from the front door
## to the street, and other paths drawn by hand. The rules:
##
## 1. One from a door leaves it at a right angle and goes straight on to the first
##    sidewalk or street.
## 2. If there is none that way, it takes a turn a few steps from the door, to the
##    nearest one.
## 3. A path goes where it was drawn, and on from its last point like that, without a turn.
## 4. None goes through a building. One that would is left out.
##
## It also paves the ground from the walls of buildings on a main street to the kerb.

## How far from the door the turn is.
const STEPS := 2.5
const LONGEST := 45.0 * WorldMap.SCALE
## How far the end is under a street, whose edge is drawn over it.
const UNDER_ROAD := 1.0
## A wall this close to a street, and this much in line with it, has pavement up to the kerb.
const PAVED := 6.0 * WorldMap.SCALE
const IN_LINE := 0.95
## How far pavement goes past the ends of its wall, to fill corners and gaps between shops.
const PAST_END := 2.5 * WorldMap.SCALE
## Bits smaller than this are only rounding.
const SPECK := 0.03

## Results: { "points", "width", "pieces": [{ "outline", "bounds", "points", "out",
## "width", "tag" }] }. Each piece is straight, and none lies over another of the same
## building.
var walkways: Array[Dictionary] = []
## The same for pavement.
var pavements: Array[Dictionary] = []

var _world: WorldMap
## [a, b, how far before it a walkway ends] of streets and sidewalks.
var _goals: Array[Array] = []


## `spots` holds a point inside each building to look at. `streets` are as
## WorldMap.add_tile() reads them, and `walks` the lines of sidewalks.
func make(world: WorldMap, spots: Array[Vector2], streets: Array[Dictionary], walks: Array[PackedVector2Array], budget: FrameBudget = null) -> void:
	_world = world
	var paved: Array[PackedVector2Array] = []
	for spot in spots:
		var id := world.building_at(spot)
		var shape := world.look_of(id) if id >= 0 else {}
		if Frontage.is_on_main_street(shape):
			_pave(id, streets, paved)
		if not shape.has("paths") and (not shape.has("door") or shape.get("walkway", "none") == "none"):
			continue
		_find_goals(world.bounds[id].grow(LONGEST), streets, walks)
		var laid: Array[PackedVector2Array] = []
		if shape.has("door") and shape.get("walkway", "none") != "none":
			var line := _from_door(id, world._lon_lat(shape.door))
			_lay(line, BuildingDetails.WALKWAYS[shape.walkway].width * WorldMap.SCALE, laid)
		for path: Array in shape.get("paths", []):
			var line := PackedVector2Array()
			for point: Array in path:
				line.append(world._lon_lat(point))
			var on := _straight_on(line[-1], (line[-1] - line[-2]).normalized())
			if on.is_finite():
				line.append(on)
			if _is_clear(line):
				_lay(line, BuildingDetails.WALKWAYS.narrow.width * WorldMap.SCALE, laid)
		if budget:
			await budget.check()


## Concrete from each wall along a street to the kerb. `paved` holds what is there already.
func _pave(id: int, streets: Array[Dictionary], paved: Array[PackedVector2Array]) -> void:
	_find_goals(_world.bounds[id].grow(PAVED), streets, [])
	var outline := _world.buildings[id]
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		if a.distance_to(b) < 2.0:
			continue
		var out := WallFinishes.way_out(a, b, outline)
		if _world.is_built_up(id, (a + b) / 2.0, out):
			continue
		var gap := 0.0
		for goal in _goals:
			if absf(out.dot((goal[1] - goal[0]).normalized())) > sqrt(1.0 - IN_LINE * IN_LINE):
				continue
			for from: Vector2 in [a, b, (a + b) / 2.0]:
				var on: Variant = Geometry2D.segment_intersects_segment(from, from + out * (PAVED + goal[2]), goal[0], goal[1])
				if on != null:
					gap = maxf(gap, from.distance_to(on) - goal[2])
		if gap < SidewalkMaker.WIDTH / 2.0:
			continue
		var along := a.direction_to(b)
		var line := PackedVector2Array([a - along * PAST_END + out * gap / 2.0, b + along * PAST_END + out * gap / 2.0])
		var taken := paved.duplicate()
		for near in _world.buildings_near(WorldMap._bounds_of(line).grow(gap)):
			taken.append(_world.buildings[near])
		var before := taken.size()
		_lay(line, gap, taken, pavements)
		paved.append_array(taken.slice(before))


func _find_goals(around: Rect2, streets: Array[Dictionary], walks: Array[PackedVector2Array]) -> void:
	_goals.clear()
	for street in streets:
		if street.bounds.intersects(around) and street.level != "tunnel" and street.level != "bridge":
			for i in range(1, street.points.size()):
				_goals.append([street.points[i - 1], street.points[i], maxf(street.half - UNDER_ROAD, 0.0)])
	for walk in walks:
		if WorldMap._bounds_of(walk).grow(1.0).intersects(around):
			for i in range(1, walk.size()):
				_goals.append([walk[i - 1], walk[i], 0.0])


func _from_door(id: int, door: Vector2) -> PackedVector2Array:
	var on_wall := _world.on_outline(id, door)
	var at: Vector2 = on_wall.at
	var straight := _straight_on(at, on_wall.out)
	if straight.is_finite() and _is_clear(PackedVector2Array([at + on_wall.out * 0.1, straight])):
		return PackedVector2Array([at, straight])
	var turn: Vector2 = at + on_wall.out * STEPS
	var best := LONGEST
	var line := PackedVector2Array()
	for goal in _goals:
		var near := Geometry2D.get_closest_point_to_segment(turn, goal[0], goal[1])
		var away := turn.distance_to(near) - float(goal[2])
		if away > 0.0 and away < best:
			var end := turn + (near - turn).normalized() * away
			if _is_clear(PackedVector2Array([at + on_wall.out * 0.1, turn, end])):
				best = away
				line = PackedVector2Array([at, turn, end])
	return line


## Where a way from a point first meets a sidewalk or street, or INF.
func _straight_on(from: Vector2, way: Vector2) -> Vector2:
	var nearest := INF
	for goal in _goals:
		var on: Variant = Geometry2D.segment_intersects_segment(from, from + way * LONGEST, goal[0], goal[1])
		if on == null:
			continue
		# At a slant, the street's edge is farther from where its middle is met.
		var square := absf(way.cross((goal[1] - goal[0]).normalized()))
		if square < 0.3:
			continue
		nearest = minf(nearest, maxf(from.distance_to(on) - float(goal[2]) / square, 0.0))
	return from + way * nearest if nearest < INF else Vector2.INF


func _is_clear(line: PackedVector2Array) -> bool:
	for id in _world.buildings_near(WorldMap._bounds_of(line)):
		if not Geometry2D.intersect_polyline_with_polygon(line, _world.buildings[id]).is_empty():
			return false
	return true


func _lay(line: PackedVector2Array, width: float, laid: Array[PackedVector2Array], into := walkways) -> void:
	var walkway := { "points": line, "width": width, "pieces": [] }
	for i in range(1, line.size()):
		var out := (line[i] - line[i - 1]).normalized()
		if out == Vector2.ZERO:
			continue
		# Past a turn by half its width, so the corner is filled.
		var end := line[i] + out * (width / 2.0 if i < line.size() - 1 else 0.0)
		var left: Array[PackedVector2Array] = [MapChunk._box_outline(line[i - 1], end, width)]
		for other in laid:
			var rest: Array[PackedVector2Array] = []
			for part in left:
				rest.append_array(Geometry2D.clip_polygons(part, other).filter(func(bit: PackedVector2Array) -> bool:
					return not Geometry2D.is_polygon_clockwise(bit) and WorldMap._area(bit) > SPECK))
			left = rest
		for part in left:
			laid.append(part)
			walkway.pieces.append({ "outline": part, "bounds": WorldMap._bounds_of(part), "points": PackedVector2Array([line[i - 1], end]),
					"out": out, "width": width, "tag": float(laid.size()) })
	if not walkway.pieces.is_empty():
		into.append(walkway)
